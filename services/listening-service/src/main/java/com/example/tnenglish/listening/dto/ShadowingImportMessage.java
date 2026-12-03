package com.example.tnenglish.listening.dto;

public record ShadowingImportMessage(
        long lessonId,
        String actor,
        String youtubeUrl,
        String stagedAudioFileName
) {
}
