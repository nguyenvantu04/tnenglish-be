package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.ProgressJpaRepository;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.UserVocabularyProgressEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCollectionEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordSetEntity;
import com.example.tnenglish.vocabularyservice.learning.api.VocabularyProgressController.LearnedWordResponse;
import com.example.tnenglish.vocabularyservice.learning.application.ProgressQueryStore;
import org.springframework.context.annotation.Profile;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Component
@Profile("!test")
@Transactional(readOnly = true)
public class JpaProgressQueryStore implements ProgressQueryStore {

    private final ProgressJpaRepository progressRepository;

    public JpaProgressQueryStore(ProgressJpaRepository progressRepository) {
        this.progressRepository = progressRepository;
    }

    @Override
    public long countLearned(String userId) {
        return progressRepository.countLearned(userId);
    }

    @Override
    public long countMastered(String userId) {
        return progressRepository.countMastered(userId);
    }

    @Override
    public long countDue(String userId, Instant cutoff) {
        return progressRepository.countDue(userId, cutoff);
    }

    @Override
    public PageResponse<LearnedWordResponse> findLearned(String userId, String status, String sort, PageBounds bounds) {
        Sort sortOrder = "ALPHABETICAL".equalsIgnoreCase(sort)
                ? Sort.by("w.word").ascending()
                : Sort.by("p.lastReviewedAt").descending();

        Page<Object[]> rows = progressRepository.findLearnedWithWords(
                userId,
                status,
                PageRequest.of(bounds.page(), bounds.size(), sortOrder));

        List<LearnedWordResponse> items = new ArrayList<>();
        for (Object[] row : rows.getContent()) {
            UserVocabularyProgressEntity p = (UserVocabularyProgressEntity) row[0];
            WordEntity w = (WordEntity) row[1];
            WordSetEntity ws = (WordSetEntity) row[2];
            VocabularyCollectionEntity c = (VocabularyCollectionEntity) row[3];

            items.add(new LearnedWordResponse(
                    p.getId(),
                    w.getId(),
                    w.getWord(),
                    w.getMeaning(),
                    w.getPronunciation(),
                    w.getPartOfSpeech(),
                    p.getStatus(),
                    p.getEaseFactor(),
                    p.getIntervalDays(),
                    p.getRepetitions(),
                    p.getLastReviewedAt(),
                    p.getNextReviewAt(),
                    c.getName(),
                    ws.getName(),
                    w.getAudioUrl()));
        }

        return PageResponse.of(items, bounds, rows.getTotalElements());
    }
}
