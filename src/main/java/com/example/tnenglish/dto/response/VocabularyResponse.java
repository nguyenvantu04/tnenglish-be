package com.example.tnenglish.dto.response;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.PartOfSpeech;

import java.time.Instant;

public record VocabularyResponse(
        Long id,
        String word,
        String meaning,
        String pronunciation,
        String exampleSentence,
        String audioUrl,
        String imageUrl,
        PartOfSpeech partOfSpeech,
        Level level,
        Long wordSetId,
        String wordSetName,
        Long vocabularySetId,
        String vocabularySetName,
        Instant createdAt,
        Instant updatedAt,
        Instant revokedAt
) {
}
