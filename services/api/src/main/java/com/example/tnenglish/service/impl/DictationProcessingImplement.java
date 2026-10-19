package com.example.tnenglish.service.impl;

import com.example.tnenglish.entity.DictationLesson;
import com.example.tnenglish.entity.DictationSentence;
import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.mapper.DictationMapper;
import com.example.tnenglish.rabbitmq.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.rabbitmq.message.DictationProcessingResult;
import com.example.tnenglish.rabbitmq.message.DictationSentencePayload;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import com.example.tnenglish.repository.DictationLessonRepository;
import com.example.tnenglish.repository.DictationSentenceRepository;
import com.example.tnenglish.service.interfaces.AudioProcessingService;
import com.example.tnenglish.service.interfaces.DictationProcessingService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.ArrayList;
import java.util.List;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Slf4j
public class DictationProcessingImplement implements DictationProcessingService {

    DictationLessonRepository lessonRepository;
    DictationSentenceRepository sentenceRepository;
    AudioProcessingService audioProcessingService;
    DictationMapper dictationMapper;
    PlatformTransactionManager transactionManager;

    // ===== Non-transactional: chỉ xử lý file (yt-dlp / ffmpeg) =====

    /**
     * Tải audio, thumbnail, phụ đề, cắt từng câu.
     * KHÔNG dùng @Transactional để không chiếm connection DB trong khi chờ subprocess.
     * Trả về {@link DictationProcessingResult} chứa dữ liệu đã xử lý, hoặc null nếu thất bại.
     */
    public DictationProcessingResult processVideoDownloadFiles(DictationVideoDownloadMessage message) {
        DictationLesson lesson = lessonRepository.findById(message.lessonId()).orElse(null);
        if (lesson == null) {
            log.warn("Lesson {} không tồn tại, bỏ qua tin tải video", message.lessonId());
            return null;
        }

        try {
            String audioRel = audioProcessingService.downloadAudio(message.youtubeUrl(), lesson.getId());
            String thumbRel = audioProcessingService.downloadThumbnail(message.youtubeUrl(), lesson.getId());

            List<DictationSentence> sentences = new ArrayList<>();
            boolean subtitlesAvailable = false;

            // Ưu tiên Groq Cloud Whisper (chuẩn xác, không bị đè sub, không mất từ).
            // Nếu chưa cấu hình key hoặc gọi lỗi, transcribeWithGroq trả null và ta fallback
            // sang pipeline tải phụ đề YouTube hiện tại.
            List<AudioProcessingService.SubtitleCue> cues =
                    audioProcessingService.transcribeWithGroq(audioRel);

            if (cues != null && !cues.isEmpty()) {
                subtitlesAvailable = true;
                List<com.example.tnenglish.dto.request.DictationSentenceRequest> autoSents =
                        audioProcessingService.cuesToDictationSentences(cues);
                for (com.example.tnenglish.dto.request.DictationSentenceRequest sr : autoSents) {
                    DictationSentence s = dictationMapper.toDictationSentence(sr);
                    s.setLesson(lesson);
                    s.setAudioUrl(null);
                    sentences.add(s);
                }
                log.info("Groq Whisper cung cấp {} câu cho lesson {}", sentences.size(), lesson.getId());
            } else {
                String subRel = audioProcessingService.downloadSubtitles(message.youtubeUrl(), lesson.getId());
                if (subRel != null) {
                    subtitlesAvailable = true;
                    List<AudioProcessingService.SubtitleCue> subCues = audioProcessingService.parseSubtitles(subRel);
                    List<com.example.tnenglish.dto.request.DictationSentenceRequest> autoSents =
                            audioProcessingService.cuesToDictationSentences(subCues);

                    for (com.example.tnenglish.dto.request.DictationSentenceRequest sr : autoSents) {
                        DictationSentence s = dictationMapper.toDictationSentence(sr);
                        s.setLesson(lesson);
                        s.setAudioUrl(null);
                        sentences.add(s);
                    }
                } else {
                    log.warn("Không có phụ đề cho lesson {}. Admin cần bổ sung thủ công.", lesson.getId());
                }
            }

            log.info("Xử lý file lesson {} hoàn tất: {} câu", lesson.getId(), sentences.size());
            return new DictationProcessingResult(lesson, audioRel, thumbRel, sentences, subtitlesAvailable);

        } catch (Exception e) {
            log.error("Tải/xử lý file lesson {} lỗi: {}", lesson.getId(), e.getMessage(), e);
            return null;
        }
    }

    // ===== Orchestrator entry-point (giữ nguyên signature cho consumer) =====

    /**
     * Orchestrator: gọi bước file (non-TX) trước, rồi bước DB (TX) sau.
     * Consumer gọi method này; implementation tự tách transaction đúng cách.
     */
    @Override
    public DictationStatus processVideoDownload(DictationVideoDownloadMessage message) {
        DictationProcessingResult result = processVideoDownloadFiles(message);
        if (result == null) {
            markLessonFailed(message.lessonId());
            return DictationStatus.FAILED;
        }
        return saveProcessedResults(result);
    }

    // ===== Transactional: chỉ persist DB =====

    /**
     * Chỉ làm việc với DB, không gọi subprocess bên ngoài.
     * @Transactional riêng biệt để không chiếm connection trong lúc yt-dlp/ffmpeg chạy.
     */
    @Override
    public DictationStatus saveProcessedResults(DictationProcessingResult result) {
        TransactionTemplate tx = new TransactionTemplate(transactionManager);
        return tx.execute(status -> {
            try {
                Long lessonId = result.lesson().getId();
                DictationLesson lesson = lessonRepository.findByIdWithSentences(lessonId).orElse(null);
                if (lesson == null) {
                    log.warn("Lesson {} không tồn tại khi lưu kết quả", lessonId);
                    return DictationStatus.FAILED;
                }

                lesson.setAudioUrl(result.audioUrl());
                lesson.setThumbnailUrl(result.thumbnailUrl());

                if (result.subtitlesAvailable()) {
                    lesson.getSentences().clear();
                    for (DictationSentence s : result.sentences()) {
                        s.setLesson(lesson);
                        lesson.getSentences().add(s);
                    }
                }

                lesson.setStatus(DictationStatus.DRAFT);
                lessonRepository.save(lesson);
                log.info("Lưu DB lesson {} hoàn tất, chuyển sang DRAFT", lesson.getId());
                return DictationStatus.DRAFT;

            } catch (Exception e) {
                log.error("Lưu DB lesson {} lỗi: {}", result.lesson().getId(), e.getMessage(), e);
                status.setRollbackOnly();
                markLessonFailed(result.lesson().getId());
                return DictationStatus.FAILED;
            }
        });
    }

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
