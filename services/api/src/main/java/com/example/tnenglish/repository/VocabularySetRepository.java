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

    Optional<VocabularySet> findBySlug(String slug);

    Page<VocabularySet> findAllByIsPublishedTrue(Pageable pageable);

    Page<VocabularySet> findByNameContainingIgnoreCaseAndIsPublishedTrue(String keyword, Pageable pageable);

    @Query("SELECT vs FROM VocabularySet vs JOIN vs.categories c " +
            "WHERE vs.isPublished = true AND c.id = :categoryId")
    Page<VocabularySet> findByCategoryId(@Param("categoryId") Long categoryId, Pageable pageable);

    @Query("SELECT vs FROM VocabularySet vs JOIN vs.categories c " +
            "WHERE vs.isPublished = true AND c.slug = :slug")
    Page<VocabularySet> findByCategorySlug(@Param("slug") String slug, Pageable pageable);

    boolean existsBySlug(String slug);

    Page<VocabularySet> findByNameContainingIgnoreCase(String keyword, Pageable pageable);

    @Query("SELECT vs FROM VocabularySet vs JOIN vs.categories c WHERE c.id = :categoryId")
    Page<VocabularySet> findByCategoryIdForAdmin(@Param("categoryId") Long categoryId, Pageable pageable);

    long countByIsPublishedTrue();
}
