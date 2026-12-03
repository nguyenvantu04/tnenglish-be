package com.example.tnenglish.listening.dto.response;

public record VideoNotificationResponse(
        Long lessonId,
        String status,
        String message
) {
}
