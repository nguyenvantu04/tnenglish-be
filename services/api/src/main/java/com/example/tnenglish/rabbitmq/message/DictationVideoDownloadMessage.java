package com.example.tnenglish.rabbitmq.message;

public record DictationVideoDownloadMessage(
        Long lessonId,
        String userId,
        String youtubeUrl
) {
}
