package com.example.tnenglish.rabbitmq.publisher;

import com.example.tnenglish.rabbitmq.constant.RabbitMqConstants;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.Objects;

/**
 * Publish job xử lý media sang media worker tách rời (dictation-service).
 *
 * <p>Chỉ tồn tại MỘT luồng: api KHÔNG tự xử lý media nữa. Mọi job đều đi qua
 * {@code dictation.video-download.external.queue} để worker tiêu thụ, rồi worker trả kết quả
 * về {@code dictation.processing.completed.v1.queue} cho api QA gate + lưu.
 */
@Service
@Slf4j
public class DictationVideoDownloadPublisher {

    private final RabbitTemplate rabbitTemplate;

    public DictationVideoDownloadPublisher(RabbitTemplate rabbitTemplate) {
        this.rabbitTemplate = rabbitTemplate;
    }

    public void publish(DictationVideoDownloadMessage message) {
        rabbitTemplate.convertAndSend(
                RabbitMqConstants.DICTATION_EXCHANGE,
                RabbitMqConstants.DICTATION_EXTERNAL_VIDEO_DOWNLOAD_ROUTING_KEY,
                Objects.requireNonNull(message, "message must not be null")
        );
    }

    /**
     * Worker chỉ được thấy job SAU khi transaction tạo lesson commit — nếu publish trước,
     * worker xử lý xong sẽ không tìm thấy lesson và job bị bỏ.
     * Chưa có transaction thì publish ngay (giữ hành vi cho caller cũ).
     */
    public void publishAfterCommit(DictationVideoDownloadMessage message) {
        Objects.requireNonNull(message, "message must not be null");

        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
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
}
