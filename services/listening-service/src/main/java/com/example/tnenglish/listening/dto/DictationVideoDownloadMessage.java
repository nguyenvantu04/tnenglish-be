package com.example.tnenglish.listening.dto;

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
