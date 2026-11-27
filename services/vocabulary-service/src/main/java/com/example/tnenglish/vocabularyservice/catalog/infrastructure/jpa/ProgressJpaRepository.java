package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface ProgressJpaRepository extends JpaRepository<UserVocabularyProgressEntity, Long> {
    long countByStatusNot(String status);

    long countByStatus(String status);

    @Query("select count(p) from UserVocabularyProgressEntity p where p.userId = :userId and p.status <> 'NEW'")
    long countLearned(@Param("userId") String userId);

    @Query("select count(p) from UserVocabularyProgressEntity p where p.userId = :userId and p.status = 'MASTERED'")
    long countMastered(@Param("userId") String userId);

    @Query("select count(p) from UserVocabularyProgressEntity p where p.userId = :userId and p.status <> 'NEW' and p.nextReviewAt is not null and p.nextReviewAt < :cutoff")
    long countDue(@Param("userId") String userId, @Param("cutoff") java.time.Instant cutoff);

    @Query(value = "select p, w, ws, c from UserVocabularyProgressEntity p, WordEntity w join w.wordSet ws join ws.collection c "
            + "where p.vocabularyId = w.id and p.userId = :userId "
            + "and (:status is null or :status = 'ALL' or p.status = :status) and p.status <> 'NEW' "
            + "order by w.word asc",
            countQuery = "select count(p) from UserVocabularyProgressEntity p "
            + "where p.userId = :userId and (:status is null or :status = 'ALL' or p.status = :status) and p.status <> 'NEW'")
    Page<Object[]> findLearnedWithWordsAlphabetical(
            @Param("userId") String userId,
            @Param("status") String status,
            Pageable pageable);

    @Query(value = "select p, w, ws, c from UserVocabularyProgressEntity p, WordEntity w join w.wordSet ws join ws.collection c "
            + "where p.vocabularyId = w.id and p.userId = :userId "
            + "and (:status is null or :status = 'ALL' or p.status = :status) and p.status <> 'NEW' "
            + "order by p.lastReviewedAt desc",
            countQuery = "select count(p) from UserVocabularyProgressEntity p "
            + "where p.userId = :userId and (:status is null or :status = 'ALL' or p.status = :status) and p.status <> 'NEW'")
    Page<Object[]> findLearnedWithWordsRecent(
            @Param("userId") String userId,
            @Param("status") String status,
            Pageable pageable);

    @Query(value = "select p, w, ws, c from UserVocabularyProgressEntity p, WordEntity w join w.wordSet ws join ws.collection c "
            + "where p.vocabularyId = w.id and p.userId = :userId "
            + "and (:status is null or :status = 'ALL' or p.status = :status) and p.status <> 'NEW' "
            + "order by p.lastReviewedAt desc",
            countQuery = "select count(p) from UserVocabularyProgressEntity p "
            + "where p.userId = :userId and (:status is null or :status = 'ALL' or p.status = :status) and p.status <> 'NEW'")
    Page<Object[]> findLearnedWithWords(
            @Param("userId") String userId,
            @Param("status") String status,
            Pageable pageable);
}

