package com.example.tnenglish.repository;

import com.example.tnenglish.entity.Category;
import com.example.tnenglish.entity.VocabularySet;
import com.example.tnenglish.repository.projection.VocabularySetsDto;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface CategoryRepository extends JpaRepository<Category, Long> {

    Optional<Category> findByIdAndRevokedAtIsNull(Long id);

    Page<Category> findAllByRevokedAtIsNull(Pageable pageable);

    Page<Category> findByNameContainingIgnoreCaseAndRevokedAtIsNull(String keyword, Pageable pageable);

    boolean existsByNameIgnoreCaseAndRevokedAtIsNull(String name);

    Page<Category> findByNameContainingIgnoreCase(String keyword, Pageable pageable);

    long countByRevokedAtIsNull();
    @Query(value = """
        SELECT vsc.vocabulary_set_id AS id
        FROM vocabulary_set_categories vsc
        JOIN vocabulary_sets vs ON vs.id = vsc.vocabulary_set_id
        WHERE vsc.category_id = :categoryId
          AND vs.revoked_at IS NULL
""", nativeQuery = true)
    List<VocabularySetsDto> findActiveVocabularySetsByCategoryId(@Param("categoryId") Long categoryId);
}
