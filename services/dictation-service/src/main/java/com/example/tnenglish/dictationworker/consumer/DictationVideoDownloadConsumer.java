package com.example.tnenglish.dictationworker.consumer;

import com.example.tnenglish.dictationworker.config.RabbitMqConfig;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.dictationworker.rabbitmq.message.DictationVideoDownloadMessage;
import com.example.tnenglish.dictationworker.service.MediaProcessingService;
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

    @RabbitListener(queues = RabbitMqConfig.INPUT_QUEUE)
    public void onMessage(DictationVideoDownloadMessage message) {
        log.info("Worker nhận lesson {}", message == null ? null : message.lessonId());

        DictationProcessingCompletedMessage completion = mediaProcessingService.process(message);
        rabbitTemplate.convertAndSend(
                RabbitMqConfig.EXCHANGE,
                RabbitMqConfig.COMPLETED_ROUTING_KEY,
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
