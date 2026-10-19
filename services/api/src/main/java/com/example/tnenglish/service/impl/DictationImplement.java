package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dto.request.DictationSentenceRequest;
import com.example.tnenglish.dto.request.DictationSubmitRequest;
import com.example.tnenglish.dto.response.DictationLessonResponse;
import com.example.tnenglish.dto.response.DictationSubmitResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.entity.DictationLesson;
import com.example.tnenglish.entity.DictationSentence;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.DictationMapper;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import com.example.tnenglish.rabbitmq.publisher.DictationVideoDownloadPublisher;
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
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.List;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Slf4j
public class DictationImplement implements DictationService {

    DictationLessonRepository lessonRepository;
    DictationSentenceRepository sentenceRepository;
    DictationResultRepository resultRepository;
    AudioProcessingService audioProcessingService;
    DictationMapper dictationMapper;
    DictationScorer dictationScorer;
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
        List<Long> submittedSentenceIds = (effectiveUserId == null)
                ? List.of()
                : resultRepository.findByUserIdAndSentenceLessonId(effectiveUserId, lesson.getId())
                        .stream()
                        .map(r -> r.getSentence().getId())
                        .toList();

        var originalSentences = response.sentences() != null
                ? response.sentences()
                : List.<com.example.tnenglish.dto.response.DictationSentenceResponse>of();

        List<com.example.tnenglish.dto.response.DictationSentenceResponse> maskedSentences =
                originalSentences.stream()
                                                                                .map(s -> new com.example.tnenglish.dto.response.DictationSentenceResponse(
                                s.id(), s.orderIndex(), s.startTime(), s.endTime(),
                                s.audioUrl(), s.transcript(), s.createdAt()
                        ))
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

        var existing = resultRepository.findByUserIdAndSentenceId(user.getId(), sentenceId);
        if (existing.isPresent()) {
            var r = existing.get();
            r.setUserAnswer(request.userAnswer());
            r.setAccuracy(result.accuracy());
            resultRepository.save(r);
        } else {
            com.example.tnenglish.entity.DictationResult newResult =
                    com.example.tnenglish.entity.DictationResult.builder()
                            .user(user)
                            .sentence(sentence)
                            .userAnswer(request.userAnswer())
                            .accuracy(result.accuracy())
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
