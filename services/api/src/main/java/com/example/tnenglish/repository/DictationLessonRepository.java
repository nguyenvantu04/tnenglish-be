package com.example.tnenglish.repository;

import com.example.tnenglish.entity.DictationLesson;
import com.example.tnenglish.enums.DictationStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface DictationLessonRepository extends JpaRepository<DictationLesson, Long> {

    Page<DictationLesson> findByStatusAndRevokedAtIsNull(DictationStatus status, Pageable pageable);

    Page<DictationLesson> findByRevokedAtIsNull(Pageable pageable);

    Optional<DictationLesson> findByIdAndRevokedAtIsNull(Long id);

    Optional<DictationLesson> findByIdAndStatusAndRevokedAtIsNull(Long id, DictationStatus status);
}
