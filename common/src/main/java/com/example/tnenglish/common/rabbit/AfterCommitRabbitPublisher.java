package com.example.tnenglish.common.rabbit;

import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.Objects;

/**
 * Helper publish RabbitMQ SAU khi transaction commit — consumer chỉ thấy dữ liệu
 * đã commit (chống race: worker đọc row không tồn tại). Chưa có transaction thì
 * publish ngay. Publisher của từng service kế thừa và truyền exchange/routing key riêng.
 */
@Slf4j
public abstract class AfterCommitRabbitPublisher {

    protected final RabbitTemplate rabbitTemplate;

    protected AfterCommitRabbitPublisher(RabbitTemplate rabbitTemplate) {
        this.rabbitTemplate = rabbitTemplate;
    }

    public void publish(String exchange, String routingKey, Object message) {
        rabbitTemplate.convertAndSend(exchange, routingKey,
                Objects.requireNonNull(message, "message must not be null"));
    }

    public void publishAfterCommit(String exchange, String routingKey, Object message) {
        Objects.requireNonNull(message, "message must not be null");
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            publish(exchange, routingKey, message);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                publish(exchange, routingKey, message);
                log.debug("Đã publish tới {}#{} sau khi transaction commit", exchange, routingKey);
            }
        });
    }
}
