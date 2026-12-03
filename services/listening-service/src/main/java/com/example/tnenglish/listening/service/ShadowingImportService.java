package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.ShadowingImportMessage;
import com.example.tnenglish.listening.storage.ShadowingCatalogStorage;

import com.example.tnenglish.mediacore.MediaAudioPipeline;
import com.example.tnenglish.mediacore.MediaPipelineConfig;
import com.example.tnenglish.mediacore.MediaSentence;
import com.example.tnenglish.listening.config.ShadowingRabbitMqConfig;
import com.example.tnenglish.listening.service.ShadowingRuntimeSettingsService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/**
 * Luồng tự động import bài Shadowing từ URL YouTube hoặc file Audio, tái sử dụng trọn bộ
 * pipeline dùng chung {@link MediaAudioPipeline} từ {@code tnenglish-media-core}.
 */
@Service
public class ShadowingImportService {

    private static final Logger log = LoggerFactory.getLogger(ShadowingImportService.class);

    private final ShadowingCatalogService catalog;
    private final ShadowingCatalogStorage media;
    private final MediaAudioPipeline pipeline;
    private final ShadowingRuntimeSettingsService runtimeSettings;
    private final RabbitTemplate rabbitTemplate;

    public ShadowingImportService(
            ShadowingCatalogService catalog,
            ShadowingCatalogStorage media,
            MediaAudioPipeline pipeline,
            ShadowingRuntimeSettingsService runtimeSettings,
            RabbitTemplate rabbitTemplate) {
        this.catalog = catalog;
        this.media = media;
        this.pipeline = pipeline;
        this.runtimeSettings = runtimeSettings;
        this.rabbitTemplate = rabbitTemplate;
    }

    public record AutoImportRequest(String youtubeUrl, String title, String level, Long topicId) {}

    @Transactional("shadowingTransactions")
    public ShadowingCatalogService.Lesson startYoutubeImport(AutoImportRequest request, String actor) {
        if (request == null || request.youtubeUrl() == null || request.youtubeUrl().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "URL YouTube không được để trống");
        }
        String youtubeUrl = request.youtubeUrl().strip();
        ShadowingCatalogService.validateYoutubeUrl(youtubeUrl);

        String title = request.title() != null && !request.title().isBlank() ? request.title().strip() : null;
        if (title == null) {
            try {
                title = pipeline.fetchYoutubeTitle(youtubeUrl, runtimeSettings.mediaPipelineConfig());
            } catch (Exception e) {
                log.warn("Không lấy được tiêu đề YouTube {}: {}", youtubeUrl, e.getMessage());
            }
        }
        if (title == null || title.isBlank()) {
            title = "Untitled YouTube Shadowing";
        }
        if (title.length() > 255) {
            title = title.substring(0, 255);
        }

        ShadowingCatalogService.Lesson lesson = catalog.createProcessingLesson(
                title, youtubeUrl, request.level(), request.topicId(), actor);
        publishAfterCommit(new ShadowingImportMessage(lesson.id(), actor, youtubeUrl, null));
        return lesson;
    }

    @Transactional("shadowingTransactions")
    public ShadowingCatalogService.Lesson startAudioImport(
            MultipartFile file, String title, String level, Long topicId, String actor
    ) throws IOException {
        if (title == null || title.isBlank() || title.strip().length() > 255) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tiêu đề là bắt buộc (tối đa 255 ký tự)");
        }
        ShadowingCatalogService.Lesson lesson = catalog.createProcessingLesson(
                title.strip(), null, level, topicId, actor);
        long lessonId = lesson.id();
        String staged = media.stageRawAudio(lessonId, file);
        Path stagedPath = media.lessonDir(lessonId).resolve(staged);
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCompletion(int status) {
                    if (status != STATUS_COMMITTED) {
                        try {
                            Files.deleteIfExists(stagedPath);
                        } catch (IOException ignored) {
                            // ignore cleanup failure
                        }
                    }
                }
            });
        }
        publishAfterCommit(new ShadowingImportMessage(lessonId, actor, null, staged));
        return lesson;
    }

    @RabbitListener(queues = ShadowingRabbitMqConfig.SHADOWING_IMPORT_QUEUE)
    public void handleImportJob(ShadowingImportMessage message) {
        if (message == null || message.lessonId() <= 0) {
            return;
        }
        long lessonId = message.lessonId();
        log.info("Shadowing import worker nhận lesson {}", lessonId);
        try {
            MediaPipelineConfig activeConfig = runtimeSettings.mediaPipelineConfig();
            Path lessonDir = media.lessonDir(lessonId);
            Path audioOutput = lessonDir.resolve("full.mp3");
            String thumbnailUrl = null;

            if (message.stagedAudioFileName() != null && !message.stagedAudioFileName().isBlank()) {
                Path staged = lessonDir.resolve(message.stagedAudioFileName()).normalize();
                if (!staged.startsWith(lessonDir) || !Files.isRegularFile(staged)) {
                    throw new IllegalStateException("Không tìm thấy file audio nguồn đã tải lên");
                }
                try {
                    pipeline.encodeToTrueCbrMp3(staged, audioOutput, activeConfig.effectiveFfmpegPath(),
                            "encode shadowing uploaded audio");
                } finally {
                    Files.deleteIfExists(staged);
                }
            } else {
                var downloaded = pipeline.downloadYoutubeAudioAndThumbnail(
                        message.youtubeUrl(), lessonDir, "full.mp3", "thumbnail.jpg", activeConfig);
                if (downloaded.thumbnailFile() != null && Files.isRegularFile(downloaded.thumbnailFile())) {
                    thumbnailUrl = "/shadowing/catalog-media/lesson-" + lessonId + "/thumbnail.jpg";
                }
            }

            var checked = pipeline.transcribeAndAlignChecked(audioOutput, activeConfig, true);
            List<MediaSentence> sentences = checked.sentences();
            if (sentences.isEmpty()) {
                throw new IllegalStateException("Không tách được câu hợp lệ nào từ audio");
            }

            String audioUrl = "/shadowing/catalog-media/lesson-" + lessonId + "/full.mp3";
            catalog.completeImportedLesson(lessonId, audioUrl, thumbnailUrl, sentences, message.actor(), checked.quality());
            log.info("Shadowing import lesson {} hoàn tất với {} câu (đã lưu DRAFT kèm word_timings)",
                    lessonId, sentences.size());
        } catch (Exception e) {
            log.error("Shadowing import lesson {} thất bại: {}", lessonId, e.getMessage(), e);
            String msg = e.getMessage() == null || e.getMessage().isBlank()
                    ? e.getClass().getSimpleName() : e.getMessage();
            catalog.failImportedLesson(lessonId, msg, message.actor());
        }
    }

    private void publishAfterCommit(ShadowingImportMessage message) {
        Runnable send = () -> rabbitTemplate.convertAndSend(
                ShadowingRabbitMqConfig.SHADOWING_EXCHANGE,
                ShadowingRabbitMqConfig.SHADOWING_IMPORT_ROUTING_KEY,
                message);
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    send.run();
                }
            });
        } else {
            send.run();
        }
    }
}
