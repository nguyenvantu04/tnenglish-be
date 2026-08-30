package com.example.tnenglish.repository;

import com.example.tnenglish.entity.VocabularySet;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface VocabularySetRepository extends JpaRepository<VocabularySet, Long> {

    Optional<VocabularySet> findByIdAndRevokedAtIsNull(Long id);

    Optional<VocabularySet> findBySlugAndRevokedAtIsNull(String slug);

    Page<VocabularySet> findAllByRevokedAtIsNullAndIsPublishedTrue(Pageable pageable);

    /** Tìm theo tên (search box trên trang Practice Vocabulary), chỉ lấy bản đã publish. */
    Page<VocabularySet> findByNameContainingIgnoreCaseAndRevokedAtIsNullAndIsPublishedTrue(
            String keyword, Pageable pageable);

    /**
     * Lọc theo Category (tag). Dùng JOIN qua bảng vocabulary_set_categories.
     * Tương ứng các tab IELTS / TOEIC / Academic / Oxford ở UI.
     */
    @Query("SELECT vs FROM VocabularySet vs JOIN vs.categories c " +
            "WHERE vs.revokedAt IS NULL AND vs.isPublished = true " +
            "AND c.revokedAt IS NULL AND c.id = :categoryId")
    Page<VocabularySet> findByCategoryId(@Param("categoryId") Long categoryId, Pageable pageable);

    /**
     * Lọc theo slug của Category (vd: "ielts"), tiện cho tab UI dùng slug.
     */
    @Query("SELECT vs FROM VocabularySet vs JOIN vs.categories c " +
            "WHERE vs.revokedAt IS NULL AND vs.isPublished = true " +
            "AND c.revokedAt IS NULL AND c.slug = :slug")
    Page<VocabularySet> findByCategorySlug(@Param("slug") String slug, Pageable pageable);

    boolean existsBySlugAndRevokedAtIsNull(String slug);

    /* ===================== Admin (bao gồm chưa publish + đã xoá mềm) ===================== */

    /** Admin: search theo tên, gồm cả chưa publish & đã xoá mềm. */
    Page<VocabularySet> findByNameContainingIgnoreCase(String keyword, Pageable pageable);

    /** Admin: lọc theo Category id, gồm cả chưa publish & đã xoá mềm. */
    @Query("SELECT vs FROM VocabularySet vs JOIN vs.categories c WHERE c.id = :categoryId")
    Page<VocabularySet> findByCategoryIdForAdmin(@Param("categoryId") Long categoryId, Pageable pageable);

    /** Đếm tổng số bộ đang hoạt động (cho dashboard). */
    long countByRevokedAtIsNull();

    /** Đếm số bộ đã publish & đang hoạt động (cho dashboard). */
    long countByRevokedAtIsNullAndIsPublishedTrue();
}
