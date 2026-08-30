package com.example.tnenglish.dto.response;

public record VideoNotificationResponse(
        Long lessonId,
        String status,
        String message
) {
}
