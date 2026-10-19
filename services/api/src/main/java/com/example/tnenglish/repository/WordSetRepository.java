package com.example.tnenglish.repository;

import com.example.tnenglish.entity.WordSet;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface WordSetRepository extends JpaRepository<WordSet, Long> {

    List<WordSet> findByVocabularySetIdOrderByDisplayOrderAsc(Long vocabularySetId);

    Page<WordSet> findByVocabularySetId(Long vocabularySetId, Pageable pageable);

    long countByVocabularySetId(Long vocabularySetId);

    boolean existsByVocabularySetIdAndDisplayOrder(Long vocabularySetId, Integer displayOrder);
}
