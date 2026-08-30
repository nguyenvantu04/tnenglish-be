package com.example.tnenglish.rabbitmq.consumer;

import com.example.tnenglish.dto.response.VideoNotificationResponse;
import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.rabbitmq.constant.RabbitMqConstants;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import com.example.tnenglish.service.interfaces.DictationProcessingService;
import com.example.tnenglish.service.interfaces.NotificationService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

@Component
@RequiredArgsConstructor
@Slf4j
public class DictationVideoDownloadConsumer {

    private final DictationProcessingService processingService;
    private final NotificationService notificationService;
    private static final String COMPLETED = "COMPLETED";
    private static final String FAILED = "FAILED";

    @RabbitListener(queues = RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_QUEUE)
    public void onMessage(DictationVideoDownloadMessage message) {
        log.info("Nhận tin tải video cho lesson {}", message.lessonId());
        try {
            DictationStatus processingStatus = processingService.processVideoDownload(message);
            if (processingStatus == DictationStatus.FAILED) {
                sendNotification(message.userId(),
                        new VideoNotificationResponse(message.lessonId(), FAILED, "Xử lý thất bại!"));
                return;
            }

            log.info("Xử lý xong lesson {}", message.lessonId());
            sendNotification(message.userId(),
                    new VideoNotificationResponse(message.lessonId(), COMPLETED, "Video đã xử lý xong!"));
        } catch (Exception e) {
            sendNotification(message.userId(),
                    new VideoNotificationResponse(message.lessonId(), FAILED, "Xử lý thất bại!"));
            log.error("Xử lý lesson {} thất bại: {}", message.lessonId(), e.getMessage(), e);
        }
    }

    private void sendNotification(String userId, VideoNotificationResponse notificationResponse) {
        if (!StringUtils.hasText(userId)) {
            log.warn("Bỏ qua thông báo video vì tin nhắn không có userId cho lesson {}",
                    notificationResponse.lessonId());
            return;
        }

        try {
            notificationService.sendVideoNotification(userId, notificationResponse);
        } catch (Exception e) {
            log.warn("Gửi thông báo video cho user {} thất bại: {}", userId, e.getMessage(), e);
        }
    }
}
