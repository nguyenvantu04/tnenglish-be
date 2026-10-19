package com.example.tnenglish.repository;

import com.example.tnenglish.entity.Category;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

@Repository
public interface CategoryRepository extends JpaRepository<Category, Long> {

    Page<Category> findByNameContainingIgnoreCase(String keyword, Pageable pageable);

    boolean existsByNameIgnoreCase(String name);

    @Query(value = "SELECT COUNT(*) FROM vocabulary_set_categories WHERE category_id = :categoryId", nativeQuery = true)
    long countVocabularySetLinksByCategoryId(@Param("categoryId") Long categoryId);
}
