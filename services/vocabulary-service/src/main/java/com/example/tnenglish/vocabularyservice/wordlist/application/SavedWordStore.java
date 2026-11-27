package com.example.tnenglish.vocabularyservice.wordlist.application;

import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;

import java.util.List;
import java.util.Optional;

/** Cổng lưu trữ sổ từ. JPA ở runtime, in-memory ở test. */
public interface SavedWordStore {

    record PageSlice(List<SavedWord> items, long totalElements) {
    }

    /** Gợi ý từ catalog (từ điển nội bộ) để tự điền nghĩa/phiên âm/audio. */
    record CatalogHint(Long vocabularyId, String meaning, String pronunciation, String partOfSpeech,
                       String audioUrl, String imageUrl, String contextSentence) {
        public CatalogHint(Long vocabularyId, String meaning, String pronunciation, String partOfSpeech, String audioUrl) {
            this(vocabularyId, meaning, pronunciation, partOfSpeech, audioUrl, null, null);
        }
    }

    /**
     * @param mastered null = tất cả, true = đã thuộc, false = đang học
     * @param source   null = mọi nguồn
     */
    PageSlice search(String userId, String keyword, Boolean mastered, String source, boolean alphabetical,
                     PageBounds bounds);

    Optional<SavedWord> find(String userId, long id);

    Optional<SavedWord> findByNormalized(String userId, String wordNormalized);

    SavedWord save(SavedWord word);

    boolean delete(String userId, long id);

    long count(String userId, Boolean mastered);

    /** Từ chưa thuộc, ưu tiên lâu chưa ôn nhất. */
    List<SavedWord> practiceCandidates(String userId, int limit);

    /** Tất cả từ của người học, ưu tiên lâu chưa ôn nhất. */
    default List<SavedWord> allPracticeCandidates(String userId, int limit) {
        return practiceCandidates(userId, limit);
    }

    Optional<CatalogHint> lookupCatalog(String wordNormalized);
}
