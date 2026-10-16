package com.example.tnenglish.dictationworker.message;

public record DictationVideoDownloadMessage(
        Long lessonId,
        String userId,
        String youtubeUrl
) {
}
