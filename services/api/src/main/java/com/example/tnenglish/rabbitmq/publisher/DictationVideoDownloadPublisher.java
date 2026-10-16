package com.example.tnenglish.rabbitmq.publisher;

import com.example.tnenglish.rabbitmq.constant.RabbitMqConstants;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.Objects;

@Service
@Slf4j
public class DictationVideoDownloadPublisher {

    private final RabbitTemplate rabbitTemplate;
    private final String workerMode;

    public DictationVideoDownloadPublisher(
            RabbitTemplate rabbitTemplate,
            @Value("${app.dictation.worker-mode:legacy}") String workerMode) {
        this.rabbitTemplate = rabbitTemplate;
        this.workerMode = workerMode;
    }

    /**
     * Publish theo mode hiện tại. Mặc định là legacy để không thay đổi hành vi cũ.
     */
    public void publish(DictationVideoDownloadMessage message) {
        rabbitTemplate.convertAndSend(
                RabbitMqConstants.DICTATION_EXCHANGE,
                routingKey(),
                Objects.requireNonNull(message, "message must not be null")
        );
    }

    /**
     * External worker chỉ được nhận job sau khi transaction tạo lesson commit thành công.
     * Nếu chưa có transaction, fallback về publish ngay để giữ behavior của các caller cũ.
     */
    public void publishAfterCommit(DictationVideoDownloadMessage message) {
        Objects.requireNonNull(message, "message must not be null");

        if (!isExternalWorkerEnabled() || !TransactionSynchronizationManager.isSynchronizationActive()) {
            publish(message);
            return;
        }

        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                publish(message);
                log.debug("Đã publish dictation lesson {} sau khi transaction commit", message.lessonId());
            }
        });
    }

    public boolean isExternalWorkerEnabled() {
        return "external".equalsIgnoreCase(workerMode);
    }

    private String routingKey() {
        return isExternalWorkerEnabled()
                ? RabbitMqConstants.DICTATION_EXTERNAL_VIDEO_DOWNLOAD_ROUTING_KEY
                : RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_ROUTING_KEY;
    }
}
