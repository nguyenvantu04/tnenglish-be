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

    default java.util.Map<String,SavedWord> findByNormalizedBatch(String userId,List<String> normalized) {
        var result=new java.util.HashMap<String,SavedWord>();
        for(String word:new java.util.LinkedHashSet<>(normalized))findByNormalized(userId,word).ifPresent(saved->result.put(word,saved));
        return result;
    }

    default java.util.Map<String,CatalogHint> lookupCatalogBatch(List<String> normalized) {
        var result=new java.util.HashMap<String,CatalogHint>();
        for(String word:new java.util.LinkedHashSet<>(normalized))lookupCatalog(word).ifPresent(hint->result.put(word,hint));
        return result;
    }

    SavedWord save(SavedWord word);

    boolean delete(String userId, long id);

    long count(String userId, Boolean mastered);

    /** Từ chưa thuộc, ưu tiên lâu chưa ôn nhất. */
    List<SavedWord> practiceCandidates(String userId, int limit);

    /** Tất cả từ của người học, ưu tiên lâu chưa ôn nhất. */
    default List<SavedWord> allPracticeCandidates(String userId, int limit) {
        return practiceCandidates(userId, limit);
    }

    /** Mục từ điển hệ thống lấy từ catalog đã xuất bản để hiển thị tra cứu nhanh. */
    record DictionaryEntry(
            Long vocabularyId,
            String word,
            String meaning,
            String pronunciation,
            String pronunciationUs,
            String pronunciationUk,
            String partOfSpeech,
            String level,
            String definitionEn,
            String exampleSentence,
            String exampleTranslation,
            String audioUrl,
            String audioUsUrl,
            String audioUkUrl,
            String imageUrl,
            String collectionName,
            String wordSetName) {
    }

    Optional<CatalogHint> lookupCatalog(String wordNormalized);

    /** Tra bản ghi chi tiết trong catalog theo từ chuẩn hoá (hỗ trợ cả dạng chia từ phổ biến). */
    default Optional<DictionaryEntry> lookupCatalogEntry(String wordNormalized) {
        return Optional.empty();
    }

    /** Tìm kiếm trong catalog hệ thống đã xuất bản (gợi ý theo tiền tố, khớp từ hoặc nghĩa). */
    default List<DictionaryEntry> searchCatalog(String query, int limit) {
        return List.of();
    }
}
