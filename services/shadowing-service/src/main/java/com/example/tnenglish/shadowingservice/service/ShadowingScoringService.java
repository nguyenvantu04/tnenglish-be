package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.shadowingservice.dto.ShadowingNotification;
import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import com.example.tnenglish.shadowingservice.entity.ShadowingAttempt;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;
import com.example.tnenglish.shadowingservice.repository.ShadowingAttemptRepository;
import com.example.tnenglish.shadowingservice.storage.ShadowingFileStorage;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.Optional;

/**
 * Orchestrator pipeline chấm điểm một attempt (chạy trong RabbitMQ consumer):
 *
 * <pre>
 *   file gốc (webm/mp4)
 *     → ffmpeg → mp3 (FE phát universal) + wav 16kHz mono (Azure yêu cầu)
 *     → engine đã chọn (Premium: Azure/Whisper; thường: Whisper)
 *     → nếu engine lỗi: chỉ Premium được fallback, metadata ghi rõ engine thay thế
 *     → update row (COMPLETED/FAILED) → STOMP notify user
 * </pre>
 *
 * Nguyên tắc xử lý lỗi: lỗi AI/ffmpeg KHÔNG ném ra ngoài — attempt chuyển FAILED
 * kèm error message, user nhận thông báo và có thể thử lại. Chỉ lỗi hạ tầng
 * không lường trước (mất DB...) mới ném để RabbitMQ retry/DLQ.
 */
@Service
@Slf4j
public class ShadowingScoringService {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private final ShadowingAttemptRepository attemptRepository;
    private final ShadowingFileStorage storage;
    private final AudioTranscoder transcoder;
    private final AzurePronunciationAssessor azureAssessor;
    private final GroqWhisperClient groqWhisperClient;
    private final LcsWordScorer lcsWordScorer;

    public ShadowingScoringService(
            ShadowingAttemptRepository attemptRepository,
            ShadowingFileStorage storage,
            AudioTranscoder transcoder,
            AzurePronunciationAssessor azureAssessor,
            GroqWhisperClient groqWhisperClient,
            LcsWordScorer lcsWordScorer) {
        this.attemptRepository = attemptRepository;
        this.storage = storage;
        this.transcoder = transcoder;
        this.azureAssessor = azureAssessor;
        this.groqWhisperClient = groqWhisperClient;
        this.lcsWordScorer = lcsWordScorer;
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
            // Người dùng nghe lại bản ghi ngay trên trình duyệt (phát từ Blob local) —
            // server không giữ file sau khi chấm: xóa gốc + mp3 dù chấm thành công hay thất bại.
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

    /** Xóa mọi biến thể file của attempt (gốc + mp3) và gỡ audioUrl — history chỉ còn điểm. */
    private void deleteStoredAudioQuietly(ShadowingAttempt attempt, String originalFileName) {
        java.util.Set<String> names = new java.util.HashSet<>();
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

    /** Toàn bộ bước chấm — mọi exception ở đây đều quy về FAILED. */
    private void scoreAttempt(ShadowingAttempt attempt, ShadowingScoringMessage message) throws Exception {
        Path original = storage.resolve(message.audioFileName());

        // 1. Transcode mp3 để FE phát được trên mọi trình duyệt. Nếu ffmpeg lỗi thì
        //    vẫn tiếp tục chấm bằng file gốc (Groq đọc được webm/mp4) — chỉ FE Safari
        //    có thể không phát lại được webm của Chrome.
        Path playable;
        try {
            playable = transcoder.toMp3(original);
            attempt.setAudioUrl(ShadowingFileStorage.audioUrl(playable.getFileName().toString()));
        } catch (Exception transcodeEx) {
            log.warn("Transcode mp3 thất bại cho attempt {} (dùng file gốc): {}",
                    attempt.getId(), transcodeEx.getMessage());
            playable = original;
        }

        // 2. Tôn trọng lựa chọn; chỉ Premium mới được chuyển engine khi lỗi.
        String requested = message.requestedScorer() == null ? ShadowingAttempt.SCORER_WHISPER
                : message.requestedScorer();
        if (!ShadowingAttempt.SCORER_WHISPER.equals(requested) && !ShadowingAttempt.SCORER_AZURE.equals(requested)) {
            throw new IllegalArgumentException("Invalid scoring engine");
        }
        if (ShadowingAttempt.SCORER_AZURE.equals(requested) && !message.allowFallback()) {
            throw new IllegalArgumentException("Azure requires Premium authorization");
        }
        ShadowingWordDetails details;
        String fallbackReason = null;
        try {
            details = assessWithEngine(requested, attempt, message, original, playable);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw e;
        } catch (Exception primaryFailure) {
            if (!message.allowFallback()) throw primaryFailure;
            String alternative = ShadowingAttempt.SCORER_AZURE.equals(requested)
                    ? ShadowingAttempt.SCORER_WHISPER : ShadowingAttempt.SCORER_AZURE;
            fallbackReason = engineConfigured(requested) ? "ENGINE_ERROR" : "ENGINE_UNAVAILABLE";
            // Không để điểm/transcript của lần chấm hỏng lẫn vào kết quả thay thế.
            attempt.setAccuracyScore(null);
            attempt.setFluencyScore(null);
            attempt.setCompletenessScore(null);
            attempt.setProsodyScore(null);
            attempt.setTranscribedText(null);
            details = assessWithEngine(alternative, attempt, message, original, playable);
        }
        attempt.setWordDetails(MAPPER.writeValueAsString(new ShadowingWordDetails(
                details.scorer(), details.words(), requested, fallbackReason)));
        attempt.setStatus(ShadowingAttempt.STATUS_COMPLETED);
        attempt.setErrorMessage(null);
    }

    private boolean engineConfigured(String engine) {
        return ShadowingAttempt.SCORER_AZURE.equals(engine)
                ? azureAssessor.isConfigured() : groqWhisperClient.isConfigured();
    }

    private ShadowingWordDetails assessWithEngine(String engine, ShadowingAttempt attempt,
            ShadowingScoringMessage message, Path original, Path playable) throws Exception {
        if (!engineConfigured(engine)) {
            throw new java.io.IOException("Scoring engine unavailable: " + engine);
        }
        return ShadowingAttempt.SCORER_AZURE.equals(engine)
                ? assessWithAzure(attempt, message, original)
                : assessWithWhisper(attempt, message, playable);
    }

    private ShadowingWordDetails assessWithAzure(
            ShadowingAttempt attempt, ShadowingScoringMessage message, Path original) throws Exception {
        Path wav = AudioTranscoder.tempWav(original);
        try {
            transcoder.toWav16kMono(original, wav);
            AzurePronunciationAssessor.Assessment assessment =
                    azureAssessor.assess(wav, message.transcript());

            attempt.setScorer(ShadowingAttempt.SCORER_AZURE);
            attempt.setAccuracyScore(assessment.accuracyScore());
            attempt.setFluencyScore(assessment.fluencyScore());
            attempt.setCompletenessScore(assessment.completenessScore());
            attempt.setProsodyScore(assessment.prosodyScore());
            return new ShadowingWordDetails(
                    ShadowingAttempt.SCORER_AZURE, assessment.words());
        } finally {
            Files.deleteIfExists(wav);
        }
    }

    private ShadowingWordDetails assessWithWhisper(
            ShadowingAttempt attempt, ShadowingScoringMessage message, Path playable) throws Exception {
        // Mime phải khớp FILE THỰC TẾ gửi đi (mp3 sau transcode, hoặc gốc khi transcode lỗi) —
        // message.mimeType() là mime bản gốc nên sai khi playable đã là mp3.
        String mimeType = mimeForAudioFile(playable);
        String spokenText = groqWhisperClient.transcribe(playable, mimeType);

        LcsWordScorer.ScoreResult score = lcsWordScorer.score(spokenText, message.transcript());

        attempt.setScorer(ShadowingAttempt.SCORER_WHISPER);
        attempt.setAccuracyScore(score.accuracy());
        attempt.setFluencyScore(null);
        attempt.setCompletenessScore(null);
        attempt.setProsodyScore(null);
        attempt.setTranscribedText(abbreviate(spokenText));
        return new ShadowingWordDetails(
                ShadowingAttempt.SCORER_WHISPER, lcsWordScorer.toWordDetails(score.diffs()));
    }

    /** Content-Type suy từ đuôi file thực tế — dùng cho multipart gửi lên Groq. */
    private static String mimeForAudioFile(Path file) {
        String name = file.getFileName().toString().toLowerCase(java.util.Locale.ROOT);
        if (name.endsWith(".mp3")) return "audio/mpeg";
        if (name.endsWith(".wav")) return "audio/wav";
        if (name.endsWith(".m4a") || name.endsWith(".mp4")) return "audio/mp4";
        if (name.endsWith(".ogg")) return "audio/ogg";
        return "audio/webm";
    }

    private static String abbreviate(String s) {
        if (s == null) {
            return null;
        }
        return s.length() > 450 ? s.substring(0, 450) : s;
    }
}
