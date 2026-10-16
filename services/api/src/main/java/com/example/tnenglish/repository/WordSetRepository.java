package com.example.tnenglish.repository;

import com.example.tnenglish.entity.WordSet;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface WordSetRepository extends JpaRepository<WordSet, Long> {

    Optional<WordSet> findByIdAndRevokedAtIsNull(Long id);

    /** Liệt kê word-set theo book, sort theo displayOrder asc. */
    List<WordSet> findByVocabularySetIdAndRevokedAtIsNullOrderByDisplayOrderAsc(Long vocabularySetId);

    Page<WordSet> findByVocabularySetIdAndRevokedAtIsNull(Long vocabularySetId, Pageable pageable);

    /** Đếm số WordSet để hiển thị "82 word sets" trên UI card. */
    long countByVocabularySetIdAndRevokedAtIsNull(Long vocabularySetId);

    /** Check trùng displayOrder trong cùng 1 VocabularySet (để báo lỗi thân thiện trước khi vướng unique constraint). */
    boolean existsByVocabularySetIdAndDisplayOrderAndRevokedAtIsNull(Long vocabularySetId, Integer displayOrder);

    /* ===================== Admin (bao gồm cả bản ghi đã xoá mềm) ===================== */

    /** Admin: liệt kê unit theo bộ (gồm cả đã xoá mềm). */
    Page<WordSet> findByVocabularySetId(Long vocabularySetId, Pageable pageable);

    /** Đếm số unit đang hoạt động (cho dashboard). */
    long countByRevokedAtIsNull();
}
