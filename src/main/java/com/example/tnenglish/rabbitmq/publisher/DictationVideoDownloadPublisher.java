package com.example.tnenglish.rabbitmq.publisher;

import com.example.tnenglish.rabbitmq.constant.RabbitMqConstants;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import lombok.RequiredArgsConstructor;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.stereotype.Service;

import java.util.Objects;

@Service
@RequiredArgsConstructor
public class DictationVideoDownloadPublisher {

    private final RabbitTemplate rabbitTemplate;

    public void publish(DictationVideoDownloadMessage message) {
        rabbitTemplate.convertAndSend(
                RabbitMqConstants.DICTATION_EXCHANGE,
                RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_ROUTING_KEY,
                Objects.requireNonNull(message, "message must not be null")
        );
    }
}
