package com.example.tnenglish.shadowingservice.catalog;

public record ShadowingImportMessage(
        long lessonId,
        String actor,
        String youtubeUrl,
        String stagedAudioFileName
) {
}
