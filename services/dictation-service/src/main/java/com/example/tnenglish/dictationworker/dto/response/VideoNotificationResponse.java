package com.example.tnenglish.dictationworker.dto.response;

public record VideoNotificationResponse(
        Long lessonId,
        String status,
        String message
) {
}
