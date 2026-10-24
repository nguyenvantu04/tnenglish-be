package com.example.tnenglish.dictationworker.repository;

import com.example.tnenglish.dictationworker.entity.DictationSentence;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface DictationSentenceRepository extends JpaRepository<DictationSentence, Long> {

    List<DictationSentence> findByLessonIdOrderByOrderIndexAsc(Long lessonId);

    long countByLessonId(Long lessonId);
}
