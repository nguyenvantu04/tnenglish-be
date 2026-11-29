package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.dto.ShadowingNotification;
import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import com.example.tnenglish.shadowingservice.entity.ShadowingAttempt;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;
import com.example.tnenglish.shadowingservice.repository.ShadowingAttemptRepository;
import com.example.tnenglish.shadowingservice.service.scoring.AzurePronunciationScorer;
import com.example.tnenglish.shadowingservice.service.scoring.PronunciationScorer;
import com.example.tnenglish.shadowingservice.service.scoring.WhisperLcsPronunciationScorer;
import com.example.tnenglish.shadowingservice.storage.ShadowingFileStorage;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.nio.file.Path;
import java.time.Instant;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

/**
 * Orchestrator pipeline chấm điểm một attempt (chạy trong RabbitMQ consumer),
 * điều phối theo Strategy Pattern ({@link PronunciationScorer}):
 * <pre>
 *   file gốc (webm/mp4)
 *     → ffmpeg → mp3 (FE phát universal)
 *     → chọn PronunciationScorer strategy theo yêu cầu (Premium: Azure/Whisper; thường: Whisper)
 *     → nếu strategy chính lỗi & được phép fallback: thử strategy thay thế và ghi rõ fallbackReason
 *     → cập nhật COMPLETED/FAILED → STOMP notify user
 * </pre>
 */
@Service
@Slf4j
public class ShadowingScoringService {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private final ShadowingAttemptRepository attemptRepository;
    private final ShadowingFileStorage storage;
    private final AudioTranscoder transcoder;
    private final Map<String, PronunciationScorer> scorers;

    @Autowired
    public ShadowingScoringService(
            ShadowingAttemptRepository attemptRepository,
            ShadowingFileStorage storage,
            AudioTranscoder transcoder,
            List<PronunciationScorer> scorerList) {
        this.attemptRepository = attemptRepository;
        this.storage = storage;
        this.transcoder = transcoder;
        Map<String, PronunciationScorer> registry = new LinkedHashMap<>();
        for (PronunciationScorer scorer : scorerList) {
            registry.put(scorer.engineKey(), scorer);
        }
        this.scorers = Map.copyOf(registry);
    }

    /** Constructor giữ tương thích ngược cho unit test tạo thủ công không qua Spring context. */
    public ShadowingScoringService(
            ShadowingAttemptRepository attemptRepository,
            ShadowingFileStorage storage,
            AudioTranscoder transcoder,
            AzurePronunciationAssessor azureAssessor,
            GroqWhisperClient groqWhisperClient,
            LcsWordScorer lcsWordScorer) {
        this(attemptRepository, storage, transcoder, List.of(
                new AzurePronunciationScorer(transcoder, azureAssessor),
                new WhisperLcsPronunciationScorer(groqWhisperClient, lcsWordScorer)));
    }

    /** Xử lý 1 job — idempotent: attempt đã COMPLETED thì bỏ qua (replay/DLQ an toàn). */
    public Optional<ShadowingNotification> process(ShadowingScoringMessage message) {
        Optional<ShadowingAttempt> existing = attemptRepository.findById(message.attemptId());
        if (existing.isEmpty()) {
            log.error("Attempt {} không tồn tại — bỏ job (có thể bị xóa bởi cleanup)", message.attemptId());
            return Optional.empty();
        }
        ShadowingAttempt attempt = existing.get();
        if (ShadowingAttempt.STATUS_COMPLETED.equals(attempt.getStatus())) {
            log.info("Attempt {} đã COMPLETED — bỏ qua job trùng", attempt.getId());
            return Optional.empty();
        }

        try {
            scoreAttempt(attempt, message);
        } catch (Exception e) {
            log.warn("Chấm attempt {} thất bại: {}", attempt.getId(), e.getMessage(), e);
            attempt.setStatus(ShadowingAttempt.STATUS_FAILED);
            attempt.setErrorMessage(abbreviate(e.getMessage()));
        } finally {
            deleteStoredAudioQuietly(attempt, message.audioFileName());
        }

        attempt.setScoredAt(Instant.now());
        attemptRepository.save(attempt);
        return Optional.of(new ShadowingNotification(
                attempt.getId(),
                attempt.getSentenceId(),
                ShadowingAttempt.STATUS_COMPLETED.equals(attempt.getStatus())
                        ? ShadowingNotification.STATUS_COMPLETED
                        : ShadowingNotification.STATUS_FAILED,
                attempt.getErrorMessage()));
    }

    private void deleteStoredAudioQuietly(ShadowingAttempt attempt, String originalFileName) {
        Set<String> names = new HashSet<>();
        if (originalFileName != null && !originalFileName.isBlank()) {
            names.add(originalFileName);
        }
        String currentUrl = attempt.getAudioUrl();
        if (currentUrl != null && !currentUrl.isBlank()) {
            names.add(currentUrl.substring(currentUrl.lastIndexOf('/') + 1));
        }
        names.forEach(storage::delete);
        attempt.setAudioUrl(null);
    }

    private void scoreAttempt(ShadowingAttempt attempt, ShadowingScoringMessage message) throws Exception {
        Path original = storage.resolve(message.audioFileName());

        Path playable;
        try {
            playable = transcoder.toMp3(original);
            attempt.setAudioUrl(ShadowingFileStorage.audioUrl(playable.getFileName().toString()));
        } catch (Exception transcodeEx) {
            log.warn("Transcode mp3 thất bại cho attempt {} (dùng file gốc): {}",
                    attempt.getId(), transcodeEx.getMessage());
            playable = original;
        }

        String requested = message.requestedScorer() == null
                ? ShadowingAttempt.SCORER_WHISPER
                : message.requestedScorer();
        PronunciationScorer primary = scorers.get(requested);
        if (primary == null) {
            throw new IllegalArgumentException("Invalid scoring engine");
        }
        if (primary.requiresPremium() && !message.allowFallback()) {
            throw new IllegalArgumentException("Azure requires Premium authorization");
        }

        ShadowingWordDetails details;
        String fallbackReason = null;
        try {
            details = runStrategy(primary, attempt, message, original, playable);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw e;
        } catch (Exception primaryFailure) {
            if (!message.allowFallback()) throw primaryFailure;
            PronunciationScorer alternative = findFallbackScorer(requested);
            if (alternative == null) throw primaryFailure;
            fallbackReason = primary.isAvailable() ? "ENGINE_ERROR" : "ENGINE_UNAVAILABLE";
            clearAttemptScores(attempt);
            details = runStrategy(alternative, attempt, message, original, playable);
        }

        attempt.setWordDetails(MAPPER.writeValueAsString(new ShadowingWordDetails(
                details.scorer(), details.words(), requested, fallbackReason,
                details.pronScore(), details.phonemeAlphabet())));
        attempt.setStatus(ShadowingAttempt.STATUS_COMPLETED);
        attempt.setErrorMessage(null);
    }

    private PronunciationScorer findFallbackScorer(String requestedKey) {
        return scorers.values().stream()
                .filter(s -> !s.engineKey().equals(requestedKey))
                .findFirst()
                .orElse(null);
    }

    private static ShadowingWordDetails runStrategy(
            PronunciationScorer scorer,
            ShadowingAttempt attempt,
            ShadowingScoringMessage message,
            Path original,
            Path playable) throws Exception {
        if (!scorer.isAvailable()) {
            throw new IOException("Scoring engine unavailable: " + scorer.engineKey());
        }
        return scorer.score(attempt, message, original, playable);
    }

    private static void clearAttemptScores(ShadowingAttempt attempt) {
        attempt.setAccuracyScore(null);
        attempt.setFluencyScore(null);
        attempt.setCompletenessScore(null);
        attempt.setProsodyScore(null);
        attempt.setTranscribedText(null);
    }

    private static String abbreviate(String s) {
        if (s == null) return null;
        return s.length() > 450 ? s.substring(0, 450) : s;
    }
}
