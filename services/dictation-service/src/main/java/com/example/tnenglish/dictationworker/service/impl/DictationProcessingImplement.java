package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.entity.DictationLesson;
import com.example.tnenglish.dictationworker.entity.DictationSentence;
import com.example.tnenglish.dictationworker.enums.DictationStatus;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationSentencePayload;
import com.example.tnenglish.dictationworker.repository.DictationLessonRepository;
import com.example.tnenglish.dictationworker.service.interfaces.DictationProcessingService;
import com.example.tnenglish.dictationworker.service.support.DictationWindowQuality;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * Nghiệp vụ dictation phía api — CHỈ QA gate rồi lưu kết quả do media worker trả về.
 *
 * <p>Toàn bộ việc tải media / Groq Whisper / cắt khoảng lặng (Silero VAD) nằm ở
 * {@code dictation-service} (worker). Ở đây KHÔNG còn nhánh xử lý media, không còn
 * yt-dlp/ffmpeg/VAD ⇒ một luồng duy nhất, không phụ thuộc mode.
 */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Slf4j
public class DictationProcessingImplement implements DictationProcessingService {

    DictationLessonRepository lessonRepository;
    DictationWordTimingExpander wordTimingExpander;

    /**
     * Dung sai QA: biên câu được phép lệch bao nhiêu so với mốc thời gian của từ.
     * Trước đây lấy từ {@code SentenceBoundaryRefiner} (bản sao trong api) — nay thuật toán media
     * chỉ còn MỘT bản duy nhất ở dictation-service, nên ngưỡng QA thuộc về chính api.
     */
    private static final double MAX_PAD_BEFORE_SECONDS = 0.10;
    private static final double MAX_PAD_AFTER_SECONDS = 0.40;

    /**
     * Persistence boundary cho worker tách rời. Chỉ nhận primitive/DTO và tạo
     * entity tại phía monolith; worker không bao giờ truyền JPA entity qua RabbitMQ.
     */
    @Override
    @Transactional
    public DictationStatus saveProcessedResults(DictationProcessingCompletedMessage message) {
        if (message == null || message.lessonId() == null) {
            throw new IllegalArgumentException("Completion message phải có lessonId");
        }

        DictationLesson lesson = lessonRepository.findByIdWithSentences(message.lessonId()).orElse(null);
        if (lesson == null) {
            log.warn("Bỏ qua completion cho lesson {} không còn tồn tại", message.lessonId());
            return DictationStatus.FAILED;
        }

        if (!"COMPLETED".equalsIgnoreCase(message.status())) {
            markLessonFailed(lesson.getId());
            return DictationStatus.FAILED;
        }

        // Completion có thể được giao lại. Không ghi đè lesson đã được admin publish/revoke.
        if (lesson.getStatus() == DictationStatus.PUBLISHED
                || lesson.getStatus() == DictationStatus.REVOKED
                || lesson.getStatus() == DictationStatus.DRAFT) {
            log.info("Bỏ qua completion trùng cho lesson {} đang ở trạng thái {}",
                    lesson.getId(), lesson.getStatus());
            return lesson.getStatus();
        }

        lesson.setAudioUrl(message.audioUrl());
        lesson.setThumbnailUrl(message.thumbnailUrl());

        // ===== QA GATE: chặn bài không đạt mốc thời gian =====
        // KHÔNG gắn câu vào lesson, commit trạng thái FAILED để bài không kẹt ở PROCESSING
        // và cũng không lọt tới học viên.
        if (message.subtitlesAvailable() && message.sentences() != null && !message.sentences().isEmpty()) {
            DictationWindowQuality.Report qa = DictationWindowQuality.validatePayloads(
                    message.sentences(),
                    MAX_PAD_BEFORE_SECONDS,
                    MAX_PAD_AFTER_SECONDS);
            log.info("Lesson {} (worker) - {}", lesson.getId(), qa.summary());
            if (!qa.pass()) {
                log.error("Lesson {} (worker) KHÔNG đạt QA gate mốc thời gian ⇒ chặn publish", lesson.getId());
                lesson.setStatus(DictationStatus.FAILED);
                lessonRepository.save(lesson);
                return DictationStatus.FAILED;
            }
        }

        if (message.subtitlesAvailable()) {
            lesson.getSentences().clear();
            List<DictationSentencePayload> payloads = message.sentences() == null
                    ? List.of()
                    : message.sentences();
            for (DictationSentencePayload payload : payloads) {
                DictationSentence sentence = DictationSentence.builder()
                        .lesson(lesson)
                        .orderIndex(payload.orderIndex())
                        .startTime(payload.startTime())
                        .endTime(payload.endTime())
                        .audioUrl(payload.audioUrl())
                        .transcript(payload.transcript())
                        .wordTimings(wordTimingExpander.toJson(payload.wordTimings()))
                        .build();
                lesson.getSentences().add(sentence);
            }
        }

        lesson.setStatus(DictationStatus.DRAFT);
        lessonRepository.save(lesson);
        log.info("Lưu completion từ external worker cho lesson {} thành công", lesson.getId());
        return DictationStatus.DRAFT;
    }

    private void markLessonFailed(Long lessonId) {
        try {
            lessonRepository.findById(lessonId).ifPresent(lesson -> {
                lesson.setStatus(DictationStatus.FAILED);
                lessonRepository.save(lesson);
            });
        } catch (Exception ex) {
            log.warn("Không thể cập nhật lesson {} thành FAILED", lessonId, ex);
        }
    }
}
