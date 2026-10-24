package com.example.tnenglish.dictationworker.rabbitmq.consumer;

import com.example.tnenglish.dictationworker.dto.response.VideoNotificationResponse;
import com.example.tnenglish.dictationworker.enums.DictationStatus;
import com.example.tnenglish.dictationworker.config.RabbitMqConfig;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.dictationworker.service.interfaces.DictationProcessingService;
import com.example.tnenglish.dictationworker.service.interfaces.NotificationService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/**
 * Nhận completion từ dictation-service và cập nhật persistence tại monolith.
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class DictationProcessingCompletedConsumer {

    private final DictationProcessingService processingService;
    private final NotificationService notificationService;

    @RabbitListener(queues = RabbitMqConfig.COMPLETED_QUEUE)
    public void onMessage(DictationProcessingCompletedMessage message) {
        if (message == null) {
            throw new IllegalArgumentException("Completion message không được null");
        }

        try {
            DictationStatus status = processingService.saveProcessedResults(message);
            String notificationStatus = status == DictationStatus.FAILED ? "FAILED" : "COMPLETED";
            String notificationMessage = status == DictationStatus.FAILED
                    ? "Xử lý thất bại!"
                    : "Video đã xử lý xong!";

            sendNotification(message.userId(), new VideoNotificationResponse(
                    message.lessonId(), notificationStatus, notificationMessage));
        } catch (RuntimeException e) {
            // Không nuốt exception persistence: Rabbit phải retry/DLQ thay vì ACK nhầm.
            log.error("Lưu completion lesson {} thất bại", message.lessonId(), e);
            throw e;
        }
    }

    private void sendNotification(String userId, VideoNotificationResponse response) {
        if (!StringUtils.hasText(userId)) {
            log.warn("Bỏ qua notification vì completion lesson {} không có userId", response.lessonId());
            return;
        }

        try {
            notificationService.sendVideoNotification(userId, response);
        } catch (Exception e) {
            // Notification không được làm requeue một completion đã lưu thành công.
            log.warn("Gửi notification cho user {} thất bại: {}", userId, e.getMessage(), e);
        }
    }
}
