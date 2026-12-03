package com.example.tnenglish.listening.repository;

import com.example.tnenglish.listening.entity.DictationLesson;
import com.example.tnenglish.listening.enums.DictationStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface DictationLessonRepository extends JpaRepository<DictationLesson, Long> {

    /** Serializes content edits, acoustic rechecks and publication for the same lesson. */
    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT l FROM DictationLesson l WHERE l.id = :id")
    Optional<DictationLesson> findForUpdate(@Param("id") Long id);

    @Query("select s.lesson.id, count(s) from DictationSentence s where s.lesson.id in :ids group by s.lesson.id")
    List<Object[]> countSentencesByLessonIds(@Param("ids") List<Long> ids);

    Page<DictationLesson> findByStatus(DictationStatus status, Pageable pageable);

    Optional<DictationLesson> findByIdAndStatus(Long id, DictationStatus status);

    @Query("SELECT l FROM DictationLesson l LEFT JOIN FETCH l.sentences WHERE l.id = :id")
    Optional<DictationLesson> findByIdWithSentences(@Param("id") Long id);

    /**
     * Các bài KHÁC cùng chủ đề đã publish, mới nhất trước — cho tab "Gợi ý bài học".
     */
    List<DictationLesson> findByCategoryIdAndStatusAndIdNotOrderByCreatedAtDesc(
            Long categoryId, DictationStatus status, Long id, Pageable pageable);
}
