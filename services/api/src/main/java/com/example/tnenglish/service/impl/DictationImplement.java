package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dto.request.DictationSentenceRequest;
import com.example.tnenglish.dto.request.DictationSubmitRequest;
import com.example.tnenglish.dto.response.DictationLessonResponse;
import com.example.tnenglish.dto.response.DictationSubmitResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.RelatedDictationLessonResponse;
import com.example.tnenglish.entity.DictationLesson;
import com.example.tnenglish.entity.DictationSentence;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.DictationMapper;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import com.example.tnenglish.rabbitmq.publisher.DictationVideoDownloadPublisher;
import com.example.tnenglish.repository.CategoryRepository;
import com.example.tnenglish.repository.DictationLessonRepository;
import com.example.tnenglish.repository.DictationResultRepository;
import com.example.tnenglish.repository.DictationSentenceRepository;
import com.example.tnenglish.service.interfaces.AudioProcessingService;
import com.example.tnenglish.service.interfaces.DictationService;
import com.example.tnenglish.service.interfaces.FileStorageService;
import com.example.tnenglish.util.CurrentUserProvider;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Slf4j
public class DictationImplement implements DictationService {

    DictationLessonRepository lessonRepository;
    CategoryRepository categoryRepository;
    DictationSentenceRepository sentenceRepository;
    DictationResultRepository resultRepository;
    AudioProcessingService audioProcessingService;
    DictationMapper dictationMapper;
    DictationScorer dictationScorer;
    DictationWordTimingExpander wordTimingExpander;
    CurrentUserProvider currentUserProvider;
    DictationVideoDownloadPublisher videoDownloadPublisher;
    FileStorageService fileStorageService;



    @Override
    @Transactional
    public DictationLessonResponse createFromSubtitles(DictationLessonAutoCreateRequest request) {
        User currentUser = currentUserProvider.getCurrentUser();

        DictationLesson lesson = new DictationLesson();
        lesson.setTitle(resolveAutoLessonTitle(request));
        lesson.setDescription(null);
        lesson.setYoutubeUrl(request.youtubeUrl());
        lesson.setLevel(request.level());
        if (request.categoryId() != null) {
            categoryRepository.findById(request.categoryId()).ifPresent(lesson::setCategory);
        }
        lesson.setStatus(DictationStatus.PROCESSING);
        lesson.setCreatedBy(currentUser);

        lesson = lessonRepository.save(lesson);


        videoDownloadPublisher.publishAfterCommit(new DictationVideoDownloadMessage(
                lesson.getId(),
                currentUser.getId(),
                request.youtubeUrl()
        ));

        return dictationMapper.toDictationLessonResponse(lesson);
    }

    @Override
    @Transactional
    public DictationLessonResponse update(Long id, DictationLessonUpdateRequest request) {
        DictationLesson lesson = findActiveOrThrow(id);

        // Chặn sửa bài đang xử lý
        if (lesson.getStatus() == DictationStatus.PROCESSING) {
            throw new AppException(ErrorCode.DICTATION_LESSON_PROCESSING);
        }

        // Chặn sửa bài đã có học sinh làm → tránh orphanRemoval gây FK violation
        long submissionCount = resultRepository.countBySentenceLessonId(lesson.getId());
        if (submissionCount > 0) {
            throw new AppException(ErrorCode.DICTATION_LESSON_HAS_SUBMISSIONS);
        }

        dictationMapper.updateDictationLesson(request, lesson);

        // Chủ đề (tuỳ chọn): null = giữ nguyên chủ đề cũ
        if (request.categoryId() != null) {
            categoryRepository.findById(request.categoryId()).ifPresent(lesson::setCategory);
        }

        lesson.getSentences().clear();

        for (DictationSentenceRequest sr : request.sentences()) {
            DictationSentence sentence = dictationMapper.toDictationSentence(sr);
            sentence.setLesson(lesson);
            sentence.setAudioUrl(null);
            lesson.getSentences().add(sentence);
        }

        return dictationMapper.toDictationLessonResponse(lesson);
    }

    @Override
    @Transactional
    public void delete(Long id) {
        DictationLesson lesson = lessonRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.DICTATION_LESSON_NOT_FOUND));

        if (lesson.getStatus() == DictationStatus.PROCESSING) {
            throw new AppException(ErrorCode.DICTATION_LESSON_PROCESSING);
        }

        if (resultRepository.countBySentenceLessonId(lesson.getId()) > 0) {
            throw new AppException(ErrorCode.DICTATION_LESSON_HAS_SUBMISSIONS);
        }

        deleteStoredFile(lesson.getAudioUrl());
        if (lesson.getSentences() != null) {
            lesson.getSentences().stream()
                    .map(DictationSentence::getAudioUrl)
                    .forEach(this::deleteStoredFile);
        }

        lessonRepository.delete(lesson);
    }

    @Override
    @Transactional
    public DictationLessonResponse updateStatus(Long id, DictationStatus status) {
        DictationLesson lesson = lessonRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.DICTATION_LESSON_NOT_FOUND));
        lesson.setStatus(status);
        return dictationMapper.toDictationLessonResponse(lessonRepository.save(lesson));
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<DictationLessonResponse> listForAdmin(Pageable pageable) {
        Page<DictationLesson> page = lessonRepository.findAll(pageable);
        return PageResponse.of(page.map(this::toResponseWithoutSentences));
    }

    @Override
    @Transactional(readOnly = true)
    public DictationLessonResponse getByIdForAdmin(Long id) {
        DictationLesson lesson = lessonRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.DICTATION_LESSON_NOT_FOUND));
        return dictationMapper.toDictationLessonResponse(lesson);
    }


    @Override
    @Transactional(readOnly = true)
    public PageResponse<DictationLessonResponse> list(Pageable pageable) {
        Page<DictationLesson> page = lessonRepository.findByStatus(
                DictationStatus.PUBLISHED, pageable);
        return PageResponse.of(page.map(this::toResponseWithoutSentences));
    }

    @Override
    @Transactional(readOnly = true)
    public DictationLessonResponse getById(Long id) {
        DictationLesson lesson = lessonRepository
                .findByIdAndStatus(id, DictationStatus.PUBLISHED)
                .orElseThrow(() -> new AppException(ErrorCode.DICTATION_LESSON_NOT_FOUND));

        DictationLessonResponse response = dictationMapper.toDictationLessonResponse(lesson);
        String userId = null;
        try {
            userId = currentUserProvider.getCurrentUserId();
        } catch (AppException ex) {
            if (ex.getErrorCode() != ErrorCode.UNAUTHENTICATED) {
                throw ex;
            }
        }

        final String effectiveUserId = userId;
        // Transcript mở khoá cho những câu user đã chấm ĐÚNG 100%. Câu nộp nhưng chưa hoàn hảo
        // vẫn bị ẩn (null) trong rail danh sách bên trái FE.
        // Dùng gợi ý (chữ cái đầu, lộ từ) KHÔNG chặn việc mở khoá: đã qua câu thì người học cần
        // đối chiếu lại đáp án đầy đủ. Cờ assisted vẫn lưu riêng để không tính là đã chinh phục.
        Set<Long> fullySolvedSentenceIds = (effectiveUserId == null)
                ? Set.of()
                : resultRepository.findByUserIdAndSentenceLessonId(effectiveUserId, lesson.getId())
                        .stream()
                        .filter(r -> r.getAccuracy() != null && r.getAccuracy() >= 100.0)
                        .map(r -> r.getSentence().getId())
                        .collect(Collectors.toSet());

        var originalSentences = response.sentences() != null
                ? response.sentences()
                : List.<com.example.tnenglish.dto.response.DictationSentenceResponse>of();

        // Mốc thời gian cue thô theo từng câu (lấy từ entity để mở rộng lại theo từ).
        Map<Long, String> rawWordTimings = lesson.getSentences().stream()
                .filter(s -> s.getWordTimings() != null && !s.getWordTimings().isBlank())
                .collect(Collectors.toMap(
                        s -> s.getId(),
                        s -> s.getWordTimings(),
                        (a, b) -> a
                ));

        List<com.example.tnenglish.dto.response.DictationSentenceResponse> maskedSentences =
                originalSentences.stream()
                                                                                .map(s -> {
                                                                                    boolean unlocked = fullySolvedSentenceIds.contains(s.id());
                                                                                    // Mốc thời gian CHỈ trả về cho câu đã mở khoá — cùng điều kiện với
                                                                                    // transcript, nên không làm lộ thêm thông tin nào.
                                                                                    List<com.example.tnenglish.dto.response.WordTimingResponse> timings =
                                                                                            unlocked
                                                                                                    ? wordTimingExpander.expand(
                                                                                                    s.transcript(),
                                                                                                    wordTimingExpander.fromJson(rawWordTimings.get(s.id())))
                                                                                                    : List.of();
                                                                                    return new com.example.tnenglish.dto.response.DictationSentenceResponse(
                                                                                            s.id(), s.orderIndex(), s.startTime(), s.endTime(),
                                                                                            s.audioUrl(),
                                                                                            unlocked ? s.transcript() : null,
                                                                                            // wordCount tính từ transcript GỐC (trước khi mask) nên
                                                                                            // vẫn có giá trị khi transcript đang bị ẩn: FE hiển thị
                                                                                            // được "x/N từ" mà không lộ nội dung đáp án.
                                                                                            DictationScorer.countWords(s.transcript()),
                                                                                            // Độ dài từng từ cũng tính từ transcript GỐC để FE
                                                                                            // vẽ được hàng chấm tiến độ khi câu còn bị ẩn.
                                                                                            s.wordLengths(),
                                                                                            s.answerWords(),
                                                                                            timings,
                                                                                            s.createdAt()
                                                                                    );
                                                                                })
                        .toList();

        return new DictationLessonResponse(
                response.id(), response.title(), response.description(),
                response.youtubeUrl(), response.audioUrl(), response.thumbnailUrl(),
                response.level(), response.status(), response.sentenceCount(),
                maskedSentences, response.createdAt(), response.updatedAt()
        );
    }

    @Override
    @Transactional
    public DictationSubmitResponse submitSentence(Long sentenceId, DictationSubmitRequest request) {
        DictationSentence sentence = sentenceRepository.findById(sentenceId)
                .orElseThrow(() -> new AppException(ErrorCode.DICTATION_SENTENCE_NOT_FOUND));

        DictationLesson lesson = sentence.getLesson();
        if (lesson.getStatus() != DictationStatus.PUBLISHED) {
            throw new AppException(ErrorCode.DICTATION_LESSON_NOT_FOUND);
        }

        User user = currentUserProvider.getCurrentUser();

        DictationSubmitResponse result = dictationScorer.score(request.userAnswer(), sentence.getTranscript());

        // Kèm mốc thời gian từng từ để giao diện cho phép bấm vào từ gõ sai
        // để nghe đúng từ đó. Response này vốn đã chứa transcript đúng nên không
        // rò rỉ thêm gì so với trước đây.
        List<com.example.tnenglish.dto.response.WordTimingResponse> wordTimings =
                wordTimingExpander.expand(
                        sentence.getTranscript(),
                        wordTimingExpander.fromJson(sentence.getWordTimings()));
        result = result.withWordTimings(wordTimings);

        // Client cũ không gửi trường `assisted` → coi như không dùng gợi ý.
        boolean assisted = Boolean.TRUE.equals(request.assisted());

        var existing = resultRepository.findByUserIdAndSentenceId(user.getId(), sentenceId);
        if (existing.isPresent()) {
            var r = existing.get();
            r.setUserAnswer(request.userAnswer());
            r.setAccuracy(result.accuracy());
            r.setAssisted(assisted);
            resultRepository.save(r);
        } else {
            com.example.tnenglish.entity.DictationResult newResult =
                    com.example.tnenglish.entity.DictationResult.builder()
                            .user(user)
                            .sentence(sentence)
                            .userAnswer(request.userAnswer())
                            .accuracy(result.accuracy())
                            .assisted(assisted)
                            .build();
            resultRepository.save(newResult);
        }

        return result;
    }

//HELPER
    private void deleteStoredFile(String url) {
        if (!StringUtils.hasText(url) || url.startsWith("http://") || url.startsWith("https://")) {
            return;
        }
        String relativePath = url.replace('\\', '/');
        int uploadsIndex = relativePath.indexOf("uploads/");
        if (uploadsIndex >= 0) {
            relativePath = relativePath.substring(uploadsIndex + "uploads/".length());
        } else if (relativePath.startsWith("/")) {
            relativePath = relativePath.substring(1);
        }
        try {
            fileStorageService.delete(relativePath);
        } catch (Exception e) {
            log.warn("Không thể xóa file âm thanh {}: {}", relativePath, e.getMessage());
        }
    }

    private DictationLesson findActiveOrThrow(Long id) {
        return lessonRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.DICTATION_LESSON_NOT_FOUND));
    }

    private String resolveAutoLessonTitle(DictationLessonAutoCreateRequest request) {
        String manualTitle = normalizeTitle(request.title());
        if (manualTitle != null) {
            return manualTitle;
        }

        String youtubeTitle = normalizeTitle(audioProcessingService.fetchYoutubeTitle(request.youtubeUrl()));
        return youtubeTitle != null ? youtubeTitle : "Untitled YouTube Dictation";
    }

    /** Các bài khác CÙNG CHỦ ĐỀ đã publish — cho tab "Gợi ý bài học" ở panel phải. */
    @Override
    @Transactional(readOnly = true)
    public List<RelatedDictationLessonResponse> getRelatedLessons(Long lessonId) {
        DictationLesson lesson = lessonRepository.findById(lessonId).orElse(null);
        if (lesson == null || lesson.getCategory() == null) {
            return List.of();
        }
        Long categoryId = lesson.getCategory().getId();
        return lessonRepository
                .findByCategoryIdAndStatusAndIdNotOrderByCreatedAtDesc(
                        categoryId, DictationStatus.PUBLISHED, lessonId, PageRequest.of(0, 12))
                .stream()
                .map(item -> new RelatedDictationLessonResponse(
                        item.getId(), item.getTitle(), item.getLevel(), item.getThumbnailUrl()))
                .toList();
    }

    private String normalizeTitle(String title) {
        if (title == null) {
            return null;
        }
        String trimmed = title.trim().replaceAll("\\s+", " ");
        if (trimmed.isBlank()) {
            return null;
        }
        return trimmed.length() > 255 ? trimmed.substring(0, 255) : trimmed;
    }


    private DictationLessonResponse toResponseWithoutSentences(DictationLesson lesson) {
        DictationLessonResponse full = dictationMapper.toDictationLessonResponse(lesson);
        return new DictationLessonResponse(
                full.id(), full.title(), full.description(),
                full.youtubeUrl(), full.audioUrl(), full.thumbnailUrl(),
                full.level(), full.status(),
                full.sentenceCount(),
                null,
                full.createdAt(), full.updatedAt()
        );
    }
}
