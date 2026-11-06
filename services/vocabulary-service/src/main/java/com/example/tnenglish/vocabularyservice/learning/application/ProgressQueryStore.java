package com.example.tnenglish.vocabularyservice.learning.application;

import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.learning.api.VocabularyProgressController.LearnedWordResponse;

import java.time.Instant;

public interface ProgressQueryStore {
    long countLearned(String userId);

    long countMastered(String userId);

    long countDue(String userId, Instant cutoff);

    PageResponse<LearnedWordResponse> findLearned(String userId, String status, String sort, PageBounds bounds);
}
