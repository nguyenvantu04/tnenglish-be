package com.example.tnenglish.dictationworker.rabbitmq.message;

public record DictationVideoDownloadMessage(
        Long lessonId,
        String userId,
        String youtubeUrl
) {
}
