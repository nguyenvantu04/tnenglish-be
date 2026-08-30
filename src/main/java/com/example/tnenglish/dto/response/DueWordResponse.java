package com.example.tnenglish.dto.response;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.PartOfSpeech;
import com.example.tnenglish.enums.VocabularyStatus;

import java.time.Instant;

/**
 * 1 từ tới hạn ôn trong phiên review: gộp thông tin từ vựng + tiến độ SRS.
 */
public record DueWordResponse(
        Long progressId,
        VocabularyStatus status,
        Instant nextReviewAt,
        Long vocabularyId,
        String word,
        String meaning,
        String pronunciation,
        String exampleSentence,
        String audioUrl,
        String imageUrl,
        PartOfSpeech partOfSpeech,
        Level level
) {
}
