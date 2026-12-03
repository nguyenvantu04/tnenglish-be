package com.example.tnenglish.listening.messaging;

import com.example.tnenglish.listening.config.DictationRabbitMqConfig;
import com.example.tnenglish.listening.dto.DictationProcessingCompletedMessage;
import com.example.tnenglish.listening.dto.DictationVideoDownloadMessage;
import com.example.tnenglish.listening.service.MediaProcessingService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.stereotype.Component;

@Component
public class DictationVideoDownloadConsumer {

    private static final Logger log = LoggerFactory.getLogger(DictationVideoDownloadConsumer.class);

    private final MediaProcessingService mediaProcessingService;
    private final RabbitTemplate rabbitTemplate;

    public DictationVideoDownloadConsumer(
            MediaProcessingService mediaProcessingService,
            RabbitTemplate rabbitTemplate) {
        this.mediaProcessingService = mediaProcessingService;
        this.rabbitTemplate = rabbitTemplate;
    }

    @RabbitListener(queues = DictationRabbitMqConfig.INPUT_QUEUE)
    public void onMessage(DictationVideoDownloadMessage message) {
        log.info("Worker nhận lesson {}", message == null ? null : message.lessonId());

        DictationProcessingCompletedMessage completion = mediaProcessingService.process(message);
        rabbitTemplate.convertAndSend(
                DictationRabbitMqConfig.EXCHANGE,
                DictationRabbitMqConfig.COMPLETED_ROUTING_KEY,
                completion
        );

        if ("FAILED".equalsIgnoreCase(completion.status())) {
            log.error("Worker xử lý lesson {} thất bại: {}",
                    completion.lessonId(), completion.errorMessage());
        } else {
            log.info("Worker xử lý lesson {} hoàn tất với {} sentence",
                    completion.lessonId(),
                    completion.sentences() == null ? 0 : completion.sentences().size());
        }
    }
}
