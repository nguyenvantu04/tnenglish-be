package com.example.tnenglish.repository;

import com.example.tnenglish.entity.UserVocabularyProgress;
import com.example.tnenglish.enums.VocabularyStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public interface UserVocabularyProgressRepository extends JpaRepository<UserVocabularyProgress, Long> {

        Optional<UserVocabularyProgress> findByUserIdAndVocabularyId(String userId, Long vocabularyId);

        long countByUserIdAndStatusNot(String userId, VocabularyStatus status);

        long countByUserIdAndStatus(String userId, VocabularyStatus status);

        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "JOIN word_sets ws ON ws.id = v.word_set_id " +
                        "JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id " +
                        "WHERE p.user_id = :userId AND p.status <> :status " +
                        "AND v.revoked_at IS NULL " +
                        "AND ws.revoked_at IS NULL " +
                        "AND vs.revoked_at IS NULL " +
                        "AND vs.is_published = 1 " +
                        "AND (:includePremium = 1 OR vs.access_level = 'FREE')",
                        nativeQuery = true)
        long countByUserIdAndStatusNotVisible(@Param("userId") String userId,
                        @Param("status") String status,
                        @Param("includePremium") boolean includePremium);

        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "JOIN word_sets ws ON ws.id = v.word_set_id " +
                        "JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id " +
                        "WHERE p.user_id = :userId AND p.status = :status " +
                        "AND v.revoked_at IS NULL " +
                        "AND ws.revoked_at IS NULL " +
                        "AND vs.revoked_at IS NULL " +
                        "AND vs.is_published = 1 " +
                        "AND (:includePremium = 1 OR vs.access_level = 'FREE')",
                        nativeQuery = true)
        long countByUserIdAndStatusVisible(@Param("userId") String userId,
                        @Param("status") String status,
                        @Param("includePremium") boolean includePremium);

        /** Due Today: tới hạn ôn và chưa MASTERED. */
        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "WHERE p.user_id = :userId " +
                        "AND p.status <> 'MASTERED' " +
                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now",
                        nativeQuery = true)
        long countDue(@Param("userId") String userId, @Param("now") Instant now);

        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "JOIN word_sets ws ON ws.id = v.word_set_id " +
                        "JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id " +
                        "WHERE p.user_id = :userId " +
                        "AND p.status <> 'MASTERED' " +
                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now " +
                        "AND v.revoked_at IS NULL " +
                        "AND ws.revoked_at IS NULL " +
                        "AND vs.revoked_at IS NULL " +
                        "AND vs.is_published = 1 " +
                        "AND (:includePremium = 1 OR vs.access_level = 'FREE')",
                        nativeQuery = true)
        long countDueVisible(@Param("userId") String userId,
                        @Param("now") Instant now,
                        @Param("includePremium") boolean includePremium);

        @Query(value = "SELECT p.* FROM user_vocabulary_progress p " +
                        "WHERE p.user_id = :userId AND p.status <> 'MASTERED' " +
                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now " +
                        "ORDER BY p.next_review_at ASC",
                        countQuery = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                                        "WHERE p.user_id = :userId AND p.status <> 'MASTERED' " +
                                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now",
                        nativeQuery = true)
        Page<UserVocabularyProgress> findDue(@Param("userId") String userId,
                        @Param("now") Instant now,
                        Pageable pageable);

        @Query(value = "SELECT p.* FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "JOIN word_sets ws ON ws.id = v.word_set_id " +
                        "JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id " +
                        "WHERE p.user_id = :userId " +
                        "AND p.status <> 'MASTERED' " +
                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now " +
                        "AND v.revoked_at IS NULL " +
                        "AND ws.revoked_at IS NULL " +
                        "AND vs.revoked_at IS NULL " +
                        "AND vs.is_published = 1 " +
                        "AND (:includePremium = 1 OR vs.access_level = 'FREE') " +
                        "ORDER BY p.next_review_at ASC",
                        countQuery = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                                        "JOIN word_sets ws ON ws.id = v.word_set_id " +
                                        "JOIN vocabulary_sets vs ON vs.id = ws.vocabulary_set_id " +
                                        "WHERE p.user_id = :userId " +
                                        "AND p.status <> 'MASTERED' " +
                                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now " +
                                        "AND v.revoked_at IS NULL " +
                                        "AND ws.revoked_at IS NULL " +
                                        "AND vs.revoked_at IS NULL " +
                                        "AND vs.is_published = 1 " +
                                        "AND (:includePremium = 1 OR vs.access_level = 'FREE')",
                        nativeQuery = true)
        Page<UserVocabularyProgress> findDueVisible(@Param("userId") String userId,
                        @Param("now") Instant now,
                        @Param("includePremium") boolean includePremium,
                        Pageable pageable);


        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "JOIN word_sets ws ON ws.id = v.word_set_id " +
                        "WHERE p.user_id = :userId " +
                        "AND p.status = 'MASTERED' " +
                        "AND ws.vocabulary_set_id = :vocabularySetId",
                        nativeQuery = true)
        long countMasteredInVocabularySet(@Param("userId") String userId,
                        @Param("vocabularySetId") Long vocabularySetId);

        long countByStatusNot(VocabularyStatus status);

        long countByStatus(VocabularyStatus status);


        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "WHERE p.user_id = :userId AND v.word_set_id = :wordSetId " +
                        "AND p.status = :status",
                        nativeQuery = true)
        long countByUserIdAndWordSetIdAndStatus(@Param("userId") String userId,
                        @Param("wordSetId") Long wordSetId,
                        @Param("status") String status);

        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "WHERE p.user_id = :userId AND v.word_set_id = :wordSetId " +
                        "AND p.status IN (:statuses)",
                        nativeQuery = true)
        long countByUserIdAndWordSetIdAndStatusIn(@Param("userId") String userId,
                        @Param("wordSetId") Long wordSetId,
                        @Param("statuses") java.util.Collection<String> statuses);

        @Query(value = "SELECT COUNT(*) FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "WHERE p.user_id = :userId AND v.word_set_id = :wordSetId " +
                        "AND p.status <> 'MASTERED' " +
                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now",
                        nativeQuery = true)
        long countDueByWordSet(@Param("userId") String userId,
                        @Param("wordSetId") Long wordSetId,
                        @Param("now") Instant now);

        @Query(value = "SELECT p.* FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "WHERE p.user_id = :userId AND v.word_set_id = :wordSetId " +
                        "AND p.status <> 'MASTERED' " +
                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now " +
                        "ORDER BY p.next_review_at ASC", countQuery = "SELECT COUNT(*) FROM user_vocabulary_progress p "
                                        +
                                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                                        "WHERE p.user_id = :userId AND v.word_set_id = :wordSetId " +
                                        "AND p.status <> 'MASTERED' " +
                                        "AND p.next_review_at IS NOT NULL AND p.next_review_at < :now", nativeQuery = true)
        Page<UserVocabularyProgress> findDueByWordSet(@Param("userId") String userId,
                        @Param("wordSetId") Long wordSetId,
                        @Param("now") Instant now,
                        Pageable pageable);

        @Query(value = "SELECT p.* FROM user_vocabulary_progress p " +
                        "JOIN vocabularies v ON v.id = p.vocabulary_id " +
                        "WHERE p.user_id = :userId AND v.word_set_id = :wordSetId", nativeQuery = true)
        List<UserVocabularyProgress> findAllByUserIdAndWordSetId(@Param("userId") String userId,
                        @Param("wordSetId") Long wordSetId);

}
