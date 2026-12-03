package com.example.tnenglish.listening.dto.response;

import com.example.tnenglish.listening.enums.DictationStatus;
import com.example.tnenglish.listening.enums.Level;

import java.time.Instant;
import java.util.List;

public record DictationLessonResponse(
        Long id,
        String title,
        String description,
        String youtubeUrl,
        String audioUrl,
        String thumbnailUrl,
        Level level,
        DictationStatus status,
        Integer sentenceCount,
        List<DictationSentenceResponse> sentences,
        Instant createdAt,
        Instant updatedAt
) {
}
