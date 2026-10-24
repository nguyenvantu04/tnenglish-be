package com.example.tnenglish.shadowingservice.dto;

import com.fasterxml.jackson.annotation.JsonInclude;

import java.time.Instant;

/** Attempt trả về cho FE (đã bao gồm điểm nếu chấm xong). */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record ShadowingAttemptResponse(
        Long id,
        Long lessonId,
        Long sentenceId,
        String audioUrl,
        String mimeType,
        Integer durationMs,
        String status,
        String scorer,
        Double accuracyScore,
        Double fluencyScore,
        Double completenessScore,
        Double prosodyScore,
        String transcribedText,
        ShadowingWordDetails wordDetails,
        String errorMessage,
        Instant createdAt,
        Instant scoredAt) {
}
