package com.example.tnenglish.dto.response;

import java.time.Instant;

public record DictationSentenceResponse(
        Long id,
        Integer orderIndex,
        Double startTime,
        Double endTime,
        String audioUrl,
        String transcript,
        Instant createdAt
) {
}
