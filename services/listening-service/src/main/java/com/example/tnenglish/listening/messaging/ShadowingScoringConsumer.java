package com.example.tnenglish.listening.messaging;

import com.example.tnenglish.listening.dto.ShadowingScoringMessage;

import com.example.tnenglish.listening.config.ShadowingRabbitMqConfig;
import com.example.tnenglish.listening.dto.ShadowingNotification;
import com.example.tnenglish.listening.service.ShadowingNotificationService;
import com.example.tnenglish.listening.service.ShadowingScoringService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * Tự tiêu thụ queue chấm điểm của service. Pipeline đã nuốt mọi lỗi AI bên trong
 * (quy về FAILED + notify) nên listener gần như không ném — chỉ lỗi DB mới đỉnh
 * xuống RabbitMQ retry 3 lần rồi DLQ {@code shadowing.scoring.dlq}.
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class ShadowingScoringConsumer {

    private final ShadowingScoringService scoringService;
    private final ShadowingNotificationService notificationService;

    @RabbitListener(queues = ShadowingRabbitMqConfig.SHADOWING_SCORING_QUEUE)
    public void onMessage(ShadowingScoringMessage message) {
        log.info("Nhận job chấm shadowing attempt {} (câu {})",
                message.attemptId(), message.sentenceId());
        scoringService.process(message).ifPresent(notification ->
                notificationService.sendShadowingNotification(message.userId(), notification));
    }
}
