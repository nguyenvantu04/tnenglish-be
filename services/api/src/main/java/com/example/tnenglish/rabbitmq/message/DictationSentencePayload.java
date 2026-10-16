package com.example.tnenglish.rabbitmq.message;

/**
 * DTO thuần dùng qua RabbitMQ; không truyền JPA entity giữa các process.
 */
public record DictationSentencePayload(
        Integer orderIndex,
        Double startTime,
        Double endTime,
        String audioUrl,
        String transcript
) {
}
