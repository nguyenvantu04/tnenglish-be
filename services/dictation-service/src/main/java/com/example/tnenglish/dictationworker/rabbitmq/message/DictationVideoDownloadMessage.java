package com.example.tnenglish.dictationworker.rabbitmq.message;

public record DictationVideoDownloadMessage(
        Long lessonId,
        String userId,
        String youtubeUrl,
        String uploadedAudio
) {
    public DictationVideoDownloadMessage(Long lessonId, String userId, String youtubeUrl) {
        this(lessonId, userId, youtubeUrl, null);
    }
}
