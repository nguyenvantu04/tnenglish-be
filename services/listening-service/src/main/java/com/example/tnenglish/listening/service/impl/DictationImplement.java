package com.example.tnenglish.listening.service.impl;

import com.example.tnenglish.listening.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.listening.dto.request.DictationLessonManualCreateRequest;
import com.example.tnenglish.listening.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.listening.dto.request.DictationSentenceRequest;
import com.example.tnenglish.listening.dto.request.DictationSubmitRequest;
import com.example.tnenglish.listening.dto.response.DictationLessonResponse;
import com.example.tnenglish.listening.dto.response.DictationSubmitResponse;
import com.example.tnenglish.listening.dto.response.DictationSentenceResponse;
import com.example.tnenglish.listening.dto.response.PageResponse;
import com.example.tnenglish.listening.dto.response.RelatedDictationLessonResponse;
import com.example.tnenglish.listening.dto.response.ShadowingSentenceDetailResponse;
import com.example.tnenglish.listening.entity.DictationLesson;
import com.example.tnenglish.listening.entity.DictationSentence;
import com.example.tnenglish.listening.enums.DictationStatus;
import com.example.tnenglish.listening.exception.DictationErrorCode;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.listening.mapper.DictationMapper;
import com.example.tnenglish.listening.dto.DictationVideoDownloadMessage;
import com.example.tnenglish.listening.messaging.DictationVideoDownloadPublisher;
import com.example.tnenglish.listening.repository.DictationLessonRepository;
import com.example.tnenglish.listening.repository.DictationResultRepository;
import com.example.tnenglish.listening.repository.DictationSentenceRepository;
import com.example.tnenglish.listening.service.AudioProcessingService;
import com.example.tnenglish.listening.service.DictationService;
import com.example.tnenglish.listening.storage.DictationFileStorage;
import com.example.tnenglish.listening.util.DictationCurrentUserIdProvider;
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
    DictationSentenceRepository sentenceRepository;
    DictationResultRepository resultRepository;
    AudioProcessingService audioProcessingService;
    DictationMapper dictationMapper;
    DictationScorer dictationScorer;
    DictationWordTimingExpander wordTimingExpander;
    DictationAudioQualityService audioQuality;
    DictationCurrentUserIdProvider currentUserProvider;
    DictationVideoDownloadPublisher videoDownloadPublisher;
    DictationFileStorage fileStorageService;
    com.example.tnenglish.listening.storage.DictationAudioUpload audioUpload;
    com.example.tnenglish.listening.service.MediaProcessingService mediaProcessingService;



    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse createFromSubtitles(DictationLessonAutoCreateRequest request) {
        String currentUserId = currentUserProvider.getCurrentUserId();

        DictationLesson lesson = new DictationLesson();
        String trimmedUrl = request.youtubeUrl() == null ? null : request.youtubeUrl().trim();
        lesson.setTitle(resolveAutoLessonTitle(request));
        lesson.setDescription(null);
        lesson.setYoutubeUrl(trimmedUrl);
        lesson.setLevel(request.level());
        if (request.categoryId() != null) {
            lesson.setCategoryId(request.categoryId());
        }
        lesson.setStatus(DictationStatus.PROCESSING);
        lesson.setCreatedById(currentUserId);

        lesson = lessonRepository.save(lesson);


        videoDownloadPublisher.publishAfterCommit(new DictationVideoDownloadMessage(
                lesson.getId(),
                currentUserId,
                trimmedUrl
        ));

        return dictationMapper.toDictationLessonResponse(lesson);
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse createFromAudio(org.springframework.web.multipart.MultipartFile file, String title,
            com.example.tnenglish.listening.enums.Level level, Long categoryId) {
        if (title == null || title.isBlank() || title.trim().length() > 255) {
            throw new AppException(DictationErrorCode.DICTATION_AUDIO_TITLE_REQUIRED);
        }
        String actor = currentUserProvider.getCurrentUserId();
        DictationLesson lesson = new DictationLesson();
        lesson.setTitle(title.trim());
        lesson.setLevel(level);
        lesson.setCategoryId(categoryId);
        lesson.setStatus(DictationStatus.PROCESSING);
        lesson.setCreatedById(actor);
        lesson = lessonRepository.saveAndFlush(lesson);
        Long id = lesson.getId();
        String staged = audioUpload.store(id, file);
        org.springframework.transaction.support.TransactionSynchronizationManager.registerSynchronization(
            new org.springframework.transaction.support.TransactionSynchronization() {
                @Override public void afterCompletion(int status) {
                    if (status != STATUS_COMMITTED) audioUpload.remove(id, staged);
                }
            });
        videoDownloadPublisher.publishAfterCommit(new DictationVideoDownloadMessage(id, actor, null, staged));
        return dictationMapper.toDictationLessonResponse(lesson);
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse createManual(DictationLessonManualCreateRequest request) {
        String actor = currentUserProvider.getCurrentUserId();
        String title = normalizeTitle(request.title());
        if (title == null) {
            throw new AppException(DictationErrorCode.DICTATION_AUDIO_TITLE_REQUIRED);
        }
        String youtubeUrl = normalizeOptionalYoutubeUrl(request.youtubeUrl());

        DictationLesson lesson = new DictationLesson();
        lesson.setTitle(title);
        lesson.setDescription(StringUtils.hasText(request.description()) ? request.description().trim() : null);
        lesson.setYoutubeUrl(youtubeUrl);
        lesson.setLevel(request.level());
        lesson.setCategoryId(request.categoryId());
        lesson.setStatus(DictationStatus.DRAFT);
        lesson.setCreatedById(actor);
        lesson = lessonRepository.saveAndFlush(lesson);

        if (request.sentences() != null && !request.sentences().isEmpty()) {
            int idx = 0;
            for (DictationSentenceRequest sr : request.sentences()) {
                validateSentenceRequest(sr);
                DictationSentence sentence = dictationMapper.toDictationSentence(sr);
                sentence.setLesson(lesson);
                sentence.setOrderIndex(idx++);
                sentence.setTranscript(sr.transcript().trim());
                sentence.setAudioUrl(sanitizeLessonSentenceAudioUrl(lesson.getId(), sr.audioUrl()));
                lesson.getSentences().add(sentence);
            }
            lesson = lessonRepository.save(lesson);
        }

        return dictationMapper.toDictationLessonResponse(lesson);
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse uploadManualLessonAudio(Long id, org.springframework.web.multipart.MultipartFile file) {
        DictationLesson lesson = findActiveOrThrow(id);
        ensureLessonEditable(lesson);

        String staged = audioUpload.storeNamed(id, "manual-source", file);
        try {
            String audioUrl = mediaProcessingService.normalizeStagedAudioToCbrMp3(id, staged, "full.mp3");
            lesson.setAudioUrl(audioUrl);
            audioQuality.invalidateReview(id);
            lesson.setAudioQualityReport(null);
            lesson = lessonRepository.save(lesson);
            return dictationMapper.toDictationLessonResponse(lesson);
        } finally {
            audioUpload.remove(id, staged);
        }
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse uploadLessonThumbnail(Long id, org.springframework.web.multipart.MultipartFile file) {
        DictationLesson lesson = findActiveOrThrow(id);
        ensureLessonEditable(lesson);

        String previousThumbnail = lesson.getThumbnailUrl();
        String storedThumbnail = audioUpload.storeThumbnail(id, file);
        lesson.setThumbnailUrl(storedThumbnail);
        lesson = lessonRepository.save(lesson);
        if (StringUtils.hasText(previousThumbnail) && !previousThumbnail.equals(storedThumbnail)) {
            deleteStoredFile(previousThumbnail);
        }
        return dictationMapper.toDictationLessonResponse(lesson);
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse clearLessonThumbnail(Long id) {
        DictationLesson lesson = findActiveOrThrow(id);
        ensureLessonEditable(lesson);

        String previousThumbnail = lesson.getThumbnailUrl();
        lesson.setThumbnailUrl(null);
        lesson = lessonRepository.save(lesson);
        deleteStoredFile(previousThumbnail);
        return dictationMapper.toDictationLessonResponse(lesson);
    }

    @Override
    @Transactional("dictationTransactions")
    public Map<String, Object> uploadManualSentenceAudio(Long id, org.springframework.web.multipart.MultipartFile file) {
        DictationLesson lesson = findActiveOrThrow(id);
        ensureLessonEditable(lesson);

        String token = java.util.UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        String staged = audioUpload.storeNamed(id, "raw-" + token, file);
        String outputFileName = "sentence-" + token + ".mp3";
        try {
            String audioUrl = mediaProcessingService.normalizeStagedAudioToCbrMp3(id, staged, outputFileName);
            double duration = mediaProcessingService.probeAudioDurationSeconds(id, outputFileName);
            return Map.of("audioUrl", audioUrl, "durationSeconds", duration);
        } finally {
            audioUpload.remove(id, staged);
        }
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse update(Long id, DictationLessonUpdateRequest request) {
        DictationLesson lesson = findActiveOrThrow(id);
        ensureLessonEditable(lesson);

        String originalContent=audioQuality.contentFingerprint(lesson);
        List<String> originalSentenceAudio=lesson.getSentences().stream().map(DictationSentence::getAudioUrl).toList();
        String originalYoutube=lesson.getYoutubeUrl();
        dictationMapper.updateDictationLesson(request, lesson);

        if (request.youtubeUrl() != null) {
            lesson.setYoutubeUrl(normalizeOptionalYoutubeUrl(request.youtubeUrl()));
        }
        if (!java.util.Objects.equals(originalYoutube,lesson.getYoutubeUrl())) lesson.setAudioQualityReport(null);

        // Chủ đề (tuỳ chọn): null = giữ nguyên chủ đề cũ
        if (request.categoryId() != null) {
            lesson.setCategoryId(request.categoryId());
        }

        // Giữ lại wordTimings cho những câu không thay đổi transcript & mốc thời gian
        // khi admin chỉ chỉnh sửa 1–2 câu bị lệch trong bài.
        Map<String, String> previousWordTimings = new java.util.HashMap<>();
        for (DictationSentence existing : lesson.getSentences()) {
            if (existing.getWordTimings() != null && !existing.getWordTimings().isBlank()) {
                previousWordTimings.put(
                        sentenceSignature(existing.getTranscript(), existing.getStartTime(), existing.getEndTime()),
                        existing.getWordTimings());
            }
        }

        lesson.getSentences().clear();

        int idx = 0;
        for (DictationSentenceRequest sr : request.sentences()) {
            validateSentenceRequest(sr);
            DictationSentence sentence = dictationMapper.toDictationSentence(sr);
            sentence.setLesson(lesson);
            sentence.setOrderIndex(idx++);
            String trimmedTranscript = sr.transcript().trim();
            sentence.setTranscript(trimmedTranscript);
            sentence.setAudioUrl(sanitizeLessonSentenceAudioUrl(lesson.getId(), sr.audioUrl()));
            if (sentence.getWordTimings() == null || sentence.getWordTimings().isBlank()) {
                String preserved = previousWordTimings.get(
                        sentenceSignature(trimmedTranscript, sr.startTime(), sr.endTime()));
                if (preserved != null) {
                    sentence.setWordTimings(preserved);
                }
            }
            lesson.getSentences().add(sentence);
        }

        // An unchanged save or metadata edit must not undo a listening approval.
        boolean audioContentChanged=!originalContent.equals(audioQuality.contentFingerprint(lesson))
                || !originalSentenceAudio.equals(lesson.getSentences().stream().map(DictationSentence::getAudioUrl).toList())
                || !java.util.Objects.equals(originalYoutube,lesson.getYoutubeUrl());
        if (audioContentChanged) audioQuality.invalidateReview(id);

        if (lesson.getStatus() == DictationStatus.FAILED && !lesson.getSentences().isEmpty()) {
            lesson.setStatus(DictationStatus.DRAFT);
        }

        // Persist generated sentence IDs/timestamps before exposing the update receipt.
        // The transaction still rolls back as a whole if flushing or mapping fails.
        lessonRepository.flush();
        return dictationMapper.toDictationLessonResponse(lesson);
    }

    private void ensureLessonEditable(DictationLesson lesson) {
        if (lesson.getStatus() == DictationStatus.PUBLISHED)
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,
                    "Ngừng xuất bản trước khi biên tập nội dung hoặc thay audio");
        if (lesson.getStatus() == DictationStatus.PROCESSING) {
            throw new AppException(DictationErrorCode.DICTATION_LESSON_PROCESSING);
        }
        long submissionCount = resultRepository.countBySentenceLessonId(lesson.getId());
        if (submissionCount > 0) {
            throw new AppException(DictationErrorCode.DICTATION_LESSON_HAS_SUBMISSIONS);
        }
    }

    private static void validateSentenceRequest(DictationSentenceRequest sr) {
        if (sr == null
                || sr.startTime() == null || sr.endTime() == null
                || !Double.isFinite(sr.startTime()) || !Double.isFinite(sr.endTime())
                || sr.startTime() < 0 || sr.endTime() <= sr.startTime() || sr.endTime() > 86400
                || !StringUtils.hasText(sr.transcript()) || sr.transcript().trim().length() > 2000) {
            throw new AppException(DictationErrorCode.DICTATION_SENTENCE_INVALID);
        }
    }

    private static String normalizeOptionalYoutubeUrl(String raw) {
        if (!StringUtils.hasText(raw)) {
            return null;
        }
        String trimmed = raw.trim();
        if (trimmed.length() > 500
                || !trimmed.matches("^(https?://)?(www\\.|m\\.)?(youtube\\.com/(watch\\?([^\\s]*&)?v=|shorts/|live/|embed/)|youtu\\.be/)[a-zA-Z0-9_-]{11}.*$")) {
            throw new AppException(DictationErrorCode.DICTATION_INVALID_YOUTUBE_URL);
        }
        return trimmed;
    }

    private static String sanitizeLessonSentenceAudioUrl(Long lessonId, String audioUrl) {
        if (!StringUtils.hasText(audioUrl) || lessonId == null) {
            return null;
        }
        String cleaned = audioUrl.trim();
        String expectedPrefix = "dictation/" + lessonId + "/";
        if (!cleaned.startsWith(expectedPrefix) || cleaned.contains("..")
                || !cleaned.matches("^dictation/\\d+/[a-zA-Z0-9._-]+\\.mp3$")) {
            return null;
        }
        return cleaned;
    }

    private static String sentenceSignature(String transcript, Double start, Double end) {
        String text = transcript == null ? "" : transcript.trim();
        long sMs = start == null ? -1 : Math.round(start * 1000.0);
        long eMs = end == null ? -1 : Math.round(end * 1000.0);
        return text + "|" + sMs + "|" + eMs;
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public void delete(Long id) {
        DictationLesson lesson = lessonRepository.findById(id)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_LESSON_NOT_FOUND));

        if (lesson.getStatus() == DictationStatus.PROCESSING) {
            throw new AppException(DictationErrorCode.DICTATION_LESSON_PROCESSING);
        }

        if (lesson.getStatus() == DictationStatus.PUBLISHED) {
            throw new AppException(DictationErrorCode.DICTATION_LESSON_PUBLISHED);
        }

        if (resultRepository.countBySentenceLessonId(lesson.getId()) > 0) {
            throw new AppException(DictationErrorCode.DICTATION_LESSON_HAS_SUBMISSIONS);
        }

        deleteStoredFile(lesson.getAudioUrl());
        deleteStoredFile(lesson.getThumbnailUrl());
        if (lesson.getSentences() != null) {
            lesson.getSentences().stream()
                    .map(DictationSentence::getAudioUrl)
                    .forEach(this::deleteStoredFile);
        }

        lessonRepository.delete(lesson);
        org.springframework.transaction.support.TransactionSynchronizationManager.registerSynchronization(
            new org.springframework.transaction.support.TransactionSynchronization() {
                @Override public void afterCommit() {
                    for (String ext : java.util.List.of("mp3", "wav", "ogg", "m4a", "webm")) {
                        audioUpload.remove(id, "source." + ext);
                    }
                }
            });
    }

    @Override
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public DictationLessonResponse updateStatus(Long id, DictationStatus status) {
        DictationLesson lesson = lessonRepository.findForUpdate(id)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_LESSON_NOT_FOUND));
        if (status == DictationStatus.PUBLISHED) {
            boolean hasSentences = lesson.getSentences() != null && !lesson.getSentences().isEmpty();
            boolean hasLessonMedia = StringUtils.hasText(lesson.getAudioUrl())
                    || StringUtils.hasText(lesson.getYoutubeUrl());
            boolean allSentencesHaveAudio = hasSentences && lesson.getSentences().stream()
                    .allMatch(s -> StringUtils.hasText(s.getAudioUrl()));
            if (!hasSentences || (!hasLessonMedia && !allSentencesHaveAudio)) {
                throw new AppException(DictationErrorCode.DICTATION_PUBLISH_INCOMPLETE);
            }
            audioQuality.requirePublishable(lesson);
        }
        lesson.setStatus(status);
        return dictationMapper.toDictationLessonResponse(lessonRepository.save(lesson));
    }

    @Override
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public PageResponse<DictationLessonResponse> listForAdmin(Pageable pageable) {
        Page<DictationLesson> page = lessonRepository.findAll(pageable);
        return listResponse(page);
    }

    @Override
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public DictationLessonResponse getByIdForAdmin(Long id) {
        DictationLesson lesson = lessonRepository.findById(id)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_LESSON_NOT_FOUND));
        return dictationMapper.toDictationLessonResponse(lesson);
    }


    @Override
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30,
            key = "{#p0.pageNumber, #p0.pageSize, #p0.sort.toString()}")
    public PageResponse<DictationLessonResponse> list(Pageable pageable) {
        Page<DictationLesson> page = lessonRepository.findByStatus(
                DictationStatus.PUBLISHED, pageable);
        return listResponse(page);
    }

    @Override
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public DictationLessonResponse getById(Long id) {
        DictationLesson lesson = lessonRepository
                .findByIdAndStatus(id, DictationStatus.PUBLISHED)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_LESSON_NOT_FOUND));

        DictationLessonResponse response = dictationMapper.toDictationLessonResponse(lesson);
        String userId = null;
        try {
            userId = currentUserProvider.getCurrentUserId();
        } catch (AppException ex) {
            if (ex.getErrorCode() != DictationErrorCode.UNAUTHENTICATED) {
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
                : List.<com.example.tnenglish.listening.dto.response.DictationSentenceResponse>of();

        // Mốc thời gian cue thô theo từng câu (lấy từ entity để mở rộng lại theo từ).
        Map<Long, String> rawWordTimings = lesson.getSentences().stream()
                .filter(s -> s.getWordTimings() != null && !s.getWordTimings().isBlank())
                .collect(Collectors.toMap(
                        s -> s.getId(),
                        s -> s.getWordTimings(),
                        (a, b) -> a
                ));

        List<com.example.tnenglish.listening.dto.response.DictationSentenceResponse> maskedSentences =
                originalSentences.stream()
                                                                                .map(s -> {
                                                                                    boolean unlocked = fullySolvedSentenceIds.contains(s.id());
                                                                                    // Mốc thời gian CHỈ trả về cho câu đã mở khoá — cùng điều kiện với
                                                                                    // transcript, nên không làm lộ thêm thông tin nào.
                                                                                    List<com.example.tnenglish.listening.dto.response.WordTimingResponse> timings =
                                                                                            unlocked
                                                                                                    ? wordTimingExpander.expand(
                                                                                                    s.transcript(),
                                                                                                    wordTimingExpander.fromJson(rawWordTimings.get(s.id())))
                                                                                                    : List.of();
                                                                                    return new com.example.tnenglish.listening.dto.response.DictationSentenceResponse(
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
    @Transactional("dictationTransactions")
    public DictationSubmitResponse submitSentence(Long sentenceId, DictationSubmitRequest request) {
        DictationSentence sentence = sentenceRepository.findById(sentenceId)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_SENTENCE_NOT_FOUND));

        DictationLesson lesson = sentence.getLesson();
        if (lesson.getStatus() != DictationStatus.PUBLISHED) {
            throw new AppException(DictationErrorCode.DICTATION_LESSON_NOT_FOUND);
        }

        String userId = currentUserProvider.getCurrentUserId();

        DictationSubmitResponse result = dictationScorer.score(request.userAnswer(), sentence.getTranscript());

        // Kèm mốc thời gian từng từ để giao diện cho phép bấm vào từ gõ sai
        // để nghe đúng từ đó. Response này vốn đã chứa transcript đúng nên không
        // rò rỉ thêm gì so với trước đây.
        List<com.example.tnenglish.listening.dto.response.WordTimingResponse> wordTimings =
                wordTimingExpander.expand(
                        sentence.getTranscript(),
                        wordTimingExpander.fromJson(sentence.getWordTimings()));
        result = result.withWordTimings(wordTimings);

        // Client cũ không gửi trường `assisted` → coi như không dùng gợi ý.
        boolean assisted = Boolean.TRUE.equals(request.assisted());

        var existing = resultRepository.findByUserIdAndSentenceId(userId, sentenceId);
        if (existing.isPresent()) {
            var r = existing.get();
            r.setUserAnswer(request.userAnswer());
            r.setAccuracy(result.accuracy());
            r.setAssisted(assisted);
            resultRepository.save(r);
        } else {
            com.example.tnenglish.listening.entity.DictationResult newResult =
                    com.example.tnenglish.listening.entity.DictationResult.builder()
                            .userId(userId)
                            .sentence(sentence)
                            .userAnswer(request.userAnswer())
                            .accuracy(result.accuracy())
                            .assisted(assisted)
                            .build();
            resultRepository.save(newResult);
        }

        return result;
    }

    @Override
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public ShadowingSentenceDetailResponse getSentenceForShadowing(Long sentenceId) {
        DictationSentence sentence = sentenceRepository.findById(sentenceId)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_SENTENCE_NOT_FOUND));
        DictationLesson lesson = sentence.getLesson();
        return new ShadowingSentenceDetailResponse(
                sentence.getId(),
                lesson.getId(),
                lesson.getStatus().name(),
                sentence.getOrderIndex(),
                sentence.getStartTime(),
                sentence.getEndTime(),
                sentence.getAudioUrl(),
                sentence.getTranscript()
        );
    }

    @Override
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public DictationLessonResponse getShadowingContent(Long lessonId) {
        DictationLesson lesson = lessonRepository
                .findByIdAndStatus(lessonId, DictationStatus.PUBLISHED)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_LESSON_NOT_FOUND));

        DictationLessonResponse base = dictationMapper.toDictationLessonResponse(lesson);

        // Shadowing NGHỊCH chế độ dictation: transcript + mốc thời gian từng từ
        // luôn hiện đầy đủ cho MỌI câu — người học cần đọc chữ để shadow theo.
        List<DictationSentenceResponse> sentences = lesson.getSentences().stream()
                .map(s -> new DictationSentenceResponse(
                        s.getId(),
                        s.getOrderIndex(),
                        s.getStartTime(),
                        s.getEndTime(),
                        s.getAudioUrl(),
                        s.getTranscript(),
                        DictationScorer.countWords(s.getTranscript()),
                        null,
                        null,
                        wordTimingExpander.expand(
                                s.getTranscript(),
                                wordTimingExpander.fromJson(s.getWordTimings())),
                        s.getCreatedAt()
                ))
                .toList();

        return new DictationLessonResponse(
                base.id(), base.title(), base.description(),
                base.youtubeUrl(), base.audioUrl(), base.thumbnailUrl(),
                base.level(), base.status(), base.sentenceCount(),
                sentences, base.createdAt(), base.updatedAt()
        );
    }

//HELPER
    @Override
    @Transactional("dictationTransactions")
    public void resetProgress(Long lessonId) {
        String userId = currentUserProvider.getCurrentUserId();
        resultRepository.deleteByUserIdAndSentenceLessonId(userId, lessonId);
    }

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
        return lessonRepository.findForUpdate(id)
                .orElseThrow(() -> new AppException(DictationErrorCode.DICTATION_LESSON_NOT_FOUND));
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
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public List<RelatedDictationLessonResponse> getRelatedLessons(Long lessonId) {
        DictationLesson lesson = lessonRepository.findById(lessonId).orElse(null);
        if (lesson == null || lesson.getCategoryId() == null) {
            return List.of();
        }
        Long categoryId = lesson.getCategoryId();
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


    private PageResponse<DictationLessonResponse> listResponse(Page<DictationLesson> page) {
        var counts = new java.util.HashMap<Long, Integer>();
        var ids = page.getContent().stream().map(DictationLesson::getId).toList();
        for (int from = 0; from < ids.size(); from += 500) {
            for (Object[] row : lessonRepository.countSentencesByLessonIds(ids.subList(from, Math.min(ids.size(), from + 500))))
                counts.put(((Number) row[0]).longValue(), Math.toIntExact(((Number) row[1]).longValue()));
        }
        return PageResponse.of(page.map(lesson -> new DictationLessonResponse(
                lesson.getId(), lesson.getTitle(), lesson.getDescription(), lesson.getYoutubeUrl(),
                lesson.getAudioUrl(), lesson.getThumbnailUrl(), lesson.getLevel(), lesson.getStatus(),
                counts.getOrDefault(lesson.getId(), 0), null, lesson.getCreatedAt(), lesson.getUpdatedAt())));
    }
}
