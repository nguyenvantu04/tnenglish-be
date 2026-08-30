package com.example.tnenglish.repository;

import com.example.tnenglish.entity.Vocabulary;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface VocabularyRepository extends JpaRepository<Vocabulary, Long> {

    Optional<Vocabulary> findByIdAndRevokedAtIsNull(Long id);

    Page<Vocabulary> findAllByRevokedAtIsNull(Pageable pageable);

    /** Liệt kê các từ trong 1 WordSet (unit). */
    Page<Vocabulary> findByWordSetIdAndRevokedAtIsNull(Long wordSetId, Pageable pageable);

    /** Đếm số từ trong 1 WordSet để hiển thị "x words" cho mỗi unit. */
    long countByWordSetIdAndRevokedAtIsNull(Long wordSetId);

    /** Liệt kê các từ trong 1 VocabularySet (book) - đi qua WordSet. */
    @Query("SELECT v FROM Vocabulary v WHERE v.revokedAt IS NULL " +
            "AND v.wordSet.revokedAt IS NULL " +
            "AND v.wordSet.vocabularySet.id = :vocabularySetId")
    Page<Vocabulary> findByVocabularySetId(@Param("vocabularySetId") Long vocabularySetId, Pageable pageable);

    /** Đếm tổng số từ của 1 VocabularySet để hiển thị "1452 words" trên card. */
    @Query("SELECT COUNT(v) FROM Vocabulary v WHERE v.revokedAt IS NULL " +
            "AND v.wordSet.revokedAt IS NULL " +
            "AND v.wordSet.vocabularySet.id = :vocabularySetId")
    long countByVocabularySetId(@Param("vocabularySetId") Long vocabularySetId);

    @Query("SELECT v FROM Vocabulary v WHERE v.revokedAt IS NULL " +
            "AND (LOWER(v.word) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
            "OR LOWER(v.meaning) LIKE LOWER(CONCAT('%', :keyword, '%')))")
    Page<Vocabulary> searchByKeyword(@Param("keyword") String keyword, Pageable pageable);

    @Query("SELECT v FROM Vocabulary v WHERE v.revokedAt IS NULL " +
            "AND v.wordSet.revokedAt IS NULL " +
            "AND v.wordSet.vocabularySet.revokedAt IS NULL " +
            "AND v.wordSet.vocabularySet.isPublished = true " +
            "AND (:includePremium = true OR v.wordSet.vocabularySet.plan = com.example.tnenglish.enums.Plan.FREE) " +
            "AND (LOWER(v.word) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
            "OR LOWER(v.meaning) LIKE LOWER(CONCAT('%', :keyword, '%')))")
    Page<Vocabulary> searchVisible(@Param("keyword") String keyword,
                                   @Param("includePremium") boolean includePremium,
                                   Pageable pageable);

    @Query("SELECT v FROM Vocabulary v WHERE v.revokedAt IS NULL " +
            "AND v.wordSet.revokedAt IS NULL " +
            "AND v.wordSet.vocabularySet.revokedAt IS NULL " +
            "AND v.wordSet.vocabularySet.isPublished = true " +
            "AND (:includePremium = true OR v.wordSet.vocabularySet.plan = com.example.tnenglish.enums.Plan.FREE)")
    Page<Vocabulary> findAllVisible(@Param("includePremium") boolean includePremium, Pageable pageable);

    boolean existsByWordIgnoreCaseAndMeaningIgnoreCaseAndWordSetIdAndRevokedAtIsNull(
            String word, String meaning, Long wordSetId);

    boolean existsByWordIgnoreCaseAndMeaningIgnoreCaseAndWordSetIdAndIdNotAndRevokedAtIsNull(
            String word, String meaning, Long wordSetId, Long id);

    /* ===================== Admin (bao gồm cả bản ghi đã xoá mềm) ===================== */

    /** Admin: liệt kê các từ trong 1 WordSet (gồm cả đã xoá mềm). */
    Page<Vocabulary> findByWordSetId(Long wordSetId, Pageable pageable);

    /** Admin: liệt kê các từ trong 1 VocabularySet (gồm cả đã xoá mềm). */
    @Query("SELECT v FROM Vocabulary v WHERE v.wordSet.vocabularySet.id = :vocabularySetId")
    Page<Vocabulary> findByVocabularySetIdForAdmin(@Param("vocabularySetId") Long vocabularySetId, Pageable pageable);

    /** Admin: search theo word/meaning (gồm cả đã xoá mềm). */
    @Query("SELECT v FROM Vocabulary v WHERE " +
            "LOWER(v.word) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
            "OR LOWER(v.meaning) LIKE LOWER(CONCAT('%', :keyword, '%'))")
    Page<Vocabulary> searchByKeywordForAdmin(@Param("keyword") String keyword, Pageable pageable);

    /** Đếm số từ đang hoạt động (cho dashboard). */
    long countByRevokedAtIsNull();
}
