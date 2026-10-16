package com.example.tnenglish.dto.response;

import com.example.tnenglish.enums.VocabularyStatus;

import java.time.Instant;


public record UserVocabularyProgressResponse(
        Long id,
        Long vocabularyId,
        String word,
        String meaning,
        VocabularyStatus status,
        Double easeFactor,
        Integer intervalDays,
        Integer repetitions,
        Instant lastReviewedAt,
        Instant nextReviewAt,
        Integer totalCorrect,
        Integer totalIncorrect,
        Instant createdAt,
        Instant updatedAt
) {
}
