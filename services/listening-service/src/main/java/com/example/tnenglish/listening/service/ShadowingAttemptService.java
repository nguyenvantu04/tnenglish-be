package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.DictationSentenceClientDto;
import com.example.tnenglish.listening.dto.ShadowingAttemptResponse;
import com.example.tnenglish.listening.dto.ShadowingWordDetails;
import com.example.tnenglish.listening.entity.ShadowingAttempt;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.listening.exception.ShadowingErrorCode;
import com.example.tnenglish.listening.dto.ShadowingScoringMessage;
import com.example.tnenglish.listening.messaging.ShadowingScoringPublisher;
import com.example.tnenglish.listening.repository.ShadowingAttemptRepository;
import com.example.tnenglish.listening.storage.ShadowingFileStorage;
import com.example.tnenglish.listening.util.ShadowingCurrentUserIdProvider;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;
import java.util.List;
import java.util.Locale;

/**
 * Vòng đời một attempt: validate → lưu file → row PENDING → publish job chấm.
 * Transcript luôn lấy từ api (không tin client), job publish SAU commit.
 */
@Service
@Slf4j
public class ShadowingAttemptService {

    private static final ObjectMapper MAPPER = new ObjectMapper();
    /** Giới hạn tối đa của Azure Speech Pronunciation Assessment REST short-audio (30 giây). */
    private static final int AZURE_MAX_DURATION_SECONDS = 30;

    private final ShadowingAttemptRepository attemptRepository;
    private final ShadowingFileStorage storage;
    private final DictationApiClient dictationApiClient;
    private final ShadowingScoringPublisher scoringPublisher;
    private final ShadowingCurrentUserIdProvider currentUserProvider;
    private final int maxDurationSeconds;
    private final int dailyAttemptCap;
    private final ShadowingScoringAccessService scoringAccess;
    private com.example.tnenglish.listening.service.ShadowingCatalogService catalog;
    private RecordingAudioInspector recordings;
    private com.example.tnenglish.listening.repository.ShadowingUsage usage;

    @org.springframework.beans.factory.annotation.Autowired
    void usageLedger(com.example.tnenglish.listening.repository.ShadowingUsage usage) { this.usage = usage; }

    /** Dùng chung validator với personal; giữ các constructor cũ cho callers hiện có. */
    @org.springframework.beans.factory.annotation.Autowired
    void recordingInspector(RecordingAudioInspector recordings) {
        this.recordings = recordings;
    }

    @org.springframework.beans.factory.annotation.Autowired
    public ShadowingAttemptService(ShadowingAttemptRepository attempts, ShadowingFileStorage storage,
            DictationApiClient legacy, ShadowingScoringPublisher publisher, ShadowingCurrentUserIdProvider users,
            ShadowingScoringAccessService access,
            @Value("${app.shadowing.max-duration-seconds:120}") int duration,
            @Value("${app.shadowing.daily-attempt-cap:100}") int cap,
            com.example.tnenglish.listening.service.ShadowingCatalogService catalog) {
        this(attempts, storage, legacy, publisher, users, access, duration, cap);
        this.catalog = catalog;
    }

    public ShadowingAttemptService(
            ShadowingAttemptRepository attemptRepository,
            ShadowingFileStorage storage,
            DictationApiClient dictationApiClient,
            ShadowingScoringPublisher scoringPublisher,
            ShadowingCurrentUserIdProvider currentUserProvider,
            ShadowingScoringAccessService scoringAccess,
            @Value("${app.shadowing.max-duration-seconds:120}") int maxDurationSeconds,
            @Value("${app.shadowing.daily-attempt-cap:100}") int dailyAttemptCap) {
        this.attemptRepository = attemptRepository;
        this.storage = storage;
        this.dictationApiClient = dictationApiClient;
        this.scoringPublisher = scoringPublisher;
        this.currentUserProvider = currentUserProvider;
        this.scoringAccess = scoringAccess;
        this.maxDurationSeconds = maxDurationSeconds;
        this.dailyAttemptCap = dailyAttemptCap;
    }

    @Transactional("shadowingTransactions")
    public ShadowingAttemptResponse submit(
            Long sentenceId, Long lessonId, MultipartFile audio, Integer durationMs) {
        return submit(sentenceId, lessonId, audio, durationMs, ShadowingAttempt.SCORER_WHISPER);
    }

    @Transactional("shadowingTransactions")
    public ShadowingAttemptResponse submit(
            Long sentenceId, Long lessonId, MultipartFile audio, Integer durationMs, String scorer) {
        String userId = currentUserProvider.getCurrentUserId();
        if (!ShadowingAttempt.SCORER_WHISPER.equals(scorer) && !ShadowingAttempt.SCORER_AZURE.equals(scorer)) {
            throw new AppException(ShadowingErrorCode.INVALID_SCORER);
        }
        boolean premium = scoringAccess.hasPremium();
        if (ShadowingAttempt.SCORER_AZURE.equals(scorer) && !premium) {
            throw new AppException(ShadowingErrorCode.PREMIUM_REQUIRED);
        }

        // 1. Runtime uses only the service-owned catalog. Legacy constructor remains for existing callers.
        if (sentenceId == null || sentenceId <= 0) throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
        DictationSentenceClientDto sentence;
        try {
            sentence = catalog == null ? dictationApiClient.fetchSentence(sentenceId) : catalog.scoringSentence(sentenceId);
        } catch (org.springframework.web.server.ResponseStatusException ex) {
            throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
        }
        if (lessonId != null && !lessonId.equals(sentence.lessonId()))
            throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
        if (sentence.transcript() == null || sentence.transcript().isBlank()) {
            throw new AppException(ShadowingErrorCode.SENTENCE_NOT_FOUND);
        }
        if (!"PUBLISHED".equalsIgnoreCase(
                sentence.lessonStatus() == null ? "" : sentence.lessonStatus())) {
            throw new AppException(ShadowingErrorCode.LESSON_NOT_PUBLISHED);
        }

        // 2. Giới hạn thời lượng + số lượt/người dùng (bảo vệ quota AI & giới hạn REST Azure 30s).
        int recordingCap = Math.min(maxDurationSeconds, 120);
        int effectiveMaxSeconds = ShadowingAttempt.SCORER_AZURE.equals(scorer)
                ? Math.min(recordingCap, AZURE_MAX_DURATION_SECONDS)
                : recordingCap;
        if (durationMs != null && durationMs > effectiveMaxSeconds * 1000L) {
            if (ShadowingAttempt.SCORER_AZURE.equals(scorer) && durationMs <= maxDurationSeconds * 1000L) {
                throw new AppException(ShadowingErrorCode.RECORDING_TOO_LONG,
                        "Azure Speech chỉ hỗ trợ bản ghi tối đa " + AZURE_MAX_DURATION_SECONDS
                                + " giây. Hãy rút gọn bản ghi hoặc chuyển sang Whisper.");
            }
            throw new AppException(ShadowingErrorCode.RECORDING_TOO_LONG);
        }

        // 3. Lưu file (validate mime đã normalize bên trong storage).
        ShadowingFileStorage.StoredAudio stored;
        try {
            stored = storage.store(audio);
        } catch (IllegalArgumentException e) {
            throw new AppException(ShadowingErrorCode.RECORDING_FILE_INVALID, e.getMessage());
        }

        try {
            if (recordings == null) throw new AppException(ShadowingErrorCode.INTERNAL_ERROR);
            recordings.inspect(storage.resolve(stored.fileName()), effectiveMaxSeconds);
        } catch (RecordingAudioInspector.InspectionException e) {
            storage.delete(stored.fileName());
            log.warn("Catalog recording rejected: reason={}", e.reason());
            switch (e.reason()) {
                case TOO_LONG -> throw new AppException(ShadowingErrorCode.RECORDING_TOO_LONG);
                case INVALID -> throw new AppException(ShadowingErrorCode.RECORDING_FILE_INVALID);
                default -> throw new AppException(ShadowingErrorCode.INTERNAL_ERROR);
            }
        } catch (RuntimeException e) {
            storage.delete(stored.fileName());
            throw e;
        }

        try {
            // 4. Row PENDING + publish job sau commit (consumer chỉ thấy row đã commit).
            // durationMs chỉ là gợi ý hiển thị/đối soát; giới hạn đã kiểm bằng audio thực phía server.
            Long effectiveLessonId = sentence.lessonId();
            ShadowingAttempt attempt = attemptRepository.save(ShadowingAttempt.builder()
                    .userId(userId)
                    .lessonId(effectiveLessonId != null ? effectiveLessonId : sentenceId)
                    .sentenceId(sentenceId)
                    .audioUrl(ShadowingFileStorage.audioUrl(stored.fileName()))
                    .mimeType(stored.contentType())
                    .durationMs(durationMs)
                    .status(ShadowingAttempt.STATUS_PENDING)
                    .scorer(scorer)
                    .build());

            if (usage == null) throw new AppException(ShadowingErrorCode.INTERNAL_ERROR);
            usage.consume(userId, "CATALOG", attempt.getId().toString(), Instant.now().minusSeconds(24 * 3600), dailyAttemptCap);

            scoringPublisher.publish(new ShadowingScoringMessage(
                    attempt.getId(),
                    userId,
                    attempt.getLessonId(),
                    sentenceId,
                    sentence.transcript(),
                    stored.fileName(),
                    stored.contentType(),
                    scorer,
                    premium));

            log.info("User {} submit shadowing attempt {} cho câu {}", userId, attempt.getId(), sentenceId);
            return toResponse(attempt);
        } catch (RuntimeException e) {
            storage.delete(stored.fileName());
            throw e;
        }
    }

    @Transactional(transactionManager = "shadowingTransactions", readOnly = true)
    public ShadowingAttemptResponse getAttempt(long id) {
        String userId = currentUserProvider.getCurrentUserId();
        ShadowingAttempt attempt = attemptRepository.findByIdAndUserId(id, userId)
                .orElseThrow(() -> new AppException(ShadowingErrorCode.ATTEMPT_NOT_FOUND));
        return toResponse(attempt);
    }

    @Transactional(transactionManager = "shadowingTransactions", readOnly = true)
    public List<ShadowingAttemptResponse> getHistory(long sentenceId, int limit) {
        String userId = currentUserProvider.getCurrentUserId();
        int safeLimit = Math.min(Math.max(limit, 1), 50);
        return attemptRepository
                .findByUserIdAndSentenceIdOrderByCreatedAtDesc(userId, sentenceId, PageRequest.of(0, safeLimit))
                .stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional("shadowingTransactions")
    public void deleteAttempt(long id) {
        String userId = currentUserProvider.getCurrentUserId();
        ShadowingAttempt attempt = attemptRepository.findByIdAndUserId(id, userId)
                .orElseThrow(() -> new AppException(ShadowingErrorCode.ATTEMPT_NOT_FOUND));
        attemptRepository.delete(attempt);
        // Xóa cả 2 biến thể file (gốc + mp3 transcode) nếu có.
        deleteFilesQuietly(attempt.getAudioUrl());
    }

    private void deleteFilesQuietly(String audioUrl) {
        if (audioUrl == null || audioUrl.isBlank()) {
            return;
        }
        String name = audioUrl.substring(audioUrl.lastIndexOf('/') + 1);
        java.util.Set<String> names = new java.util.HashSet<>();
        names.add(name);
        int dot = name.lastIndexOf('.');
        if (dot > 0) {
            String base = name.substring(0, dot);
            names.add(base + ".mp3");
            names.add(base + ".webm");
            names.add(base + ".m4a");
        }
        names.forEach(storage::delete);
    }

    private ShadowingAttemptResponse toResponse(ShadowingAttempt attempt) {
        ShadowingWordDetails details = null;
        if (attempt.getWordDetails() != null && !attempt.getWordDetails().isBlank()) {
            try {
                details = MAPPER.readValue(attempt.getWordDetails(), ShadowingWordDetails.class);
            } catch (Exception e) {
                log.warn("word_details của attempt {} hỏng JSON: {}", attempt.getId(), e.getMessage());
            }
        }
        return new ShadowingAttemptResponse(
                attempt.getId(),
                attempt.getLessonId(),
                attempt.getSentenceId(),
                attempt.getAudioUrl(),
                attempt.getMimeType(),
                attempt.getDurationMs(),
                attempt.getStatus() == null ? null : attempt.getStatus().toUpperCase(Locale.ROOT),
                attempt.getScorer(),
                attempt.getAccuracyScore(),
                attempt.getFluencyScore(),
                attempt.getCompletenessScore(),
                attempt.getProsodyScore(),
                attempt.getTranscribedText(),
                details,
                attempt.getErrorMessage(),
                attempt.getCreatedAt(),
                attempt.getScoredAt());
    }
}
