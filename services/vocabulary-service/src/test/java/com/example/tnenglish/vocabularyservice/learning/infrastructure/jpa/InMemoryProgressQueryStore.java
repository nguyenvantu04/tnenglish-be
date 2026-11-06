package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.learning.api.VocabularyProgressController.LearnedWordResponse;
import com.example.tnenglish.vocabularyservice.learning.application.ProgressQueryStore;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

public class InMemoryProgressQueryStore implements ProgressQueryStore {
    private long learned = 0;
    private long mastered = 0;
    private long due = 0;
    private final List<LearnedWordResponse> items = new ArrayList<>();

    public void setCounts(long learned, long mastered, long due) {
        this.learned = learned;
        this.mastered = mastered;
        this.due = due;
    }

    public void addLearned(LearnedWordResponse item) {
        this.items.add(item);
    }

    @Override
    public long countLearned(String userId) {
        return learned;
    }

    @Override
    public long countMastered(String userId) {
        return mastered;
    }

    @Override
    public long countDue(String userId, Instant cutoff) {
        return due;
    }

    @Override
    public PageResponse<LearnedWordResponse> findLearned(String userId, String status, String sort, PageBounds bounds) {
        return PageResponse.of(items, bounds, items.size());
    }
}
