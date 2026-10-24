package com.example.tnenglish.shadowingservice.rabbitmq;

import com.example.tnenglish.common.rabbit.AfterCommitRabbitPublisher;
import com.example.tnenglish.shadowingservice.config.RabbitMqConfig;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.stereotype.Service;

/**
 * Publish job chấm điểm shadowing — kế thừa logic publishAfterCommit
 * của thư viện common (consumer chỉ thấy job sau khi row PENDING commit).
 */
@Service
@Slf4j
public class ShadowingScoringPublisher extends AfterCommitRabbitPublisher {

    public ShadowingScoringPublisher(RabbitTemplate rabbitTemplate) {
        super(rabbitTemplate);
    }

    public void publish(ShadowingScoringMessage message) {
        publishAfterCommit(
                RabbitMqConfig.SHADOWING_EXCHANGE,
                RabbitMqConfig.SHADOWING_SCORING_ROUTING_KEY,
                message);
    }
}
