package com.example.tnenglish.dictationworker.repository;

import com.example.tnenglish.dictationworker.entity.DictationResult;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface DictationResultRepository extends JpaRepository<DictationResult, Long> {

    Optional<DictationResult> findByUserIdAndSentenceId(String userId, Long sentenceId);

    List<DictationResult> findByUserIdAndSentenceLessonId(String userId, Long lessonId);

    long countByUserIdAndSentenceLessonId(String userId, Long lessonId);

    long countBySentenceLessonId(Long lessonId);

    void deleteByUserIdAndSentenceLessonId(String userId, Long lessonId);
}
