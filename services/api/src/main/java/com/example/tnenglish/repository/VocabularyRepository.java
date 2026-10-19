package com.example.tnenglish.repository;

import com.example.tnenglish.entity.Vocabulary;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

@Repository
public interface VocabularyRepository extends JpaRepository<Vocabulary, Long> {

    Page<Vocabulary> findByWordSetId(Long wordSetId, Pageable pageable);

    long countByWordSetId(Long wordSetId);

    @Query("SELECT v FROM Vocabulary v WHERE v.wordSet.vocabularySet.id = :vocabularySetId")
    Page<Vocabulary> findByVocabularySetId(@Param("vocabularySetId") Long vocabularySetId, Pageable pageable);

    @Query("SELECT COUNT(v) FROM Vocabulary v WHERE v.wordSet.vocabularySet.id = :vocabularySetId")
    long countByVocabularySetId(@Param("vocabularySetId") Long vocabularySetId);

    @Query("SELECT v FROM Vocabulary v WHERE " +
            "LOWER(v.word) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
            "OR LOWER(v.meaning) LIKE LOWER(CONCAT('%', :keyword, '%'))")
    Page<Vocabulary> searchByKeyword(@Param("keyword") String keyword, Pageable pageable);

    @Query("SELECT v FROM Vocabulary v WHERE " +
            "v.wordSet.vocabularySet.isPublished = true " +
            "AND (:includePremium = true OR v.wordSet.vocabularySet.plan = com.example.tnenglish.enums.Plan.FREE) " +
            "AND (LOWER(v.word) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
            "OR LOWER(v.meaning) LIKE LOWER(CONCAT('%', :keyword, '%')))")
    Page<Vocabulary> searchVisible(@Param("keyword") String keyword,
                                   @Param("includePremium") boolean includePremium,
                                   Pageable pageable);

    @Query("SELECT v FROM Vocabulary v WHERE " +
            "v.wordSet.vocabularySet.isPublished = true " +
            "AND (:includePremium = true OR v.wordSet.vocabularySet.plan = com.example.tnenglish.enums.Plan.FREE)")
    Page<Vocabulary> findAllVisible(@Param("includePremium") boolean includePremium, Pageable pageable);

    boolean existsByWordIgnoreCaseAndMeaningIgnoreCaseAndWordSetId(
            String word, String meaning, Long wordSetId);

    boolean existsByWordIgnoreCaseAndMeaningIgnoreCaseAndWordSetIdAndIdNot(
            String word, String meaning, Long wordSetId, Long id);

    @Query("SELECT v FROM Vocabulary v WHERE v.wordSet.vocabularySet.id = :vocabularySetId")
    Page<Vocabulary> findByVocabularySetIdForAdmin(@Param("vocabularySetId") Long vocabularySetId, Pageable pageable);

    @Query("SELECT v FROM Vocabulary v WHERE " +
            "LOWER(v.word) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
            "OR LOWER(v.meaning) LIKE LOWER(CONCAT('%', :keyword, '%'))")
    Page<Vocabulary> searchByKeywordForAdmin(@Param("keyword") String keyword, Pageable pageable);
}
