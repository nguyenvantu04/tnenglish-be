package com.example.tnenglish.vocabularyservice.integration.events;

import java.time.Instant;
import java.util.UUID;

/**
 * Contract sự kiện review. Publisher chưa bật. Không chứa nội dung từ hay câu trả lời thô.
 * Helper publish sau commit của common không phải outbox và không đảm bảo không mất event.
 */
public record ReviewAcceptedEventV1(
        UUID eventId,
        String eventType,
        int schemaVersion,
        Instant occurredAt,
        String userId,
        String aggregateId,
        long aggregateRevision,
        Payload payload) {
    public static final String TYPE = "vocabulary.review-accepted.v1";

    public ReviewAcceptedEventV1 {
        if (!TYPE.equals(eventType) || schemaVersion != 1) {
            throw new IllegalArgumentException("Unsupported review event contract");
        }
    }

    public record Payload(
            UUID sessionId,
            long vocabularyId,
            String intent,
            String rating,
            boolean firstLearned,
            String schedulerVersion) {
    }
}
