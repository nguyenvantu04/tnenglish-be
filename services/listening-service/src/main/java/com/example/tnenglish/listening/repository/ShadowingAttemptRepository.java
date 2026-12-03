package com.example.tnenglish.listening.repository;

import com.example.tnenglish.listening.entity.ShadowingAttempt;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public interface ShadowingAttemptRepository extends JpaRepository<ShadowingAttempt, Long> {

    Optional<ShadowingAttempt> findByIdAndUserId(Long id, String userId);

    /** Lịch sử các bản ghi của một user cho một câu, mới nhất trước. */
    List<ShadowingAttempt> findByUserIdAndSentenceIdOrderByCreatedAtDesc(
            String userId, Long sentenceId, Pageable pageable);

    /** Đếm số lần ghi âm trong 24h qua — phục vụ giới hạn hằng ngày. */
    long countByUserIdAndCreatedAtAfter(String userId, Instant after);

    /** Bản ghi cũ hơn mốc thời gian — job dọn dẹp xóa theo retention-days. */
    List<ShadowingAttempt> findByCreatedAtBefore(Instant before);

    /**
     * Danh sách ID nằm NGOÀI K bản mới nhất của mỗi cặp (user, sentence) —
     * job dọn dẹp dùng để xóa phần "đuôi" lịch sử, giữ lại K bản gần nhất mỗi câu.
     */
    @Query(value = """
            SELECT a.id FROM shadowing.shadowing_attempts a
            WHERE a.created_at < (
                SELECT MIN(k.created_at) FROM (
                    SELECT TOP (:keepPerSentence) g.created_at
                    FROM shadowing.shadowing_attempts g
                    WHERE g.user_id = a.user_id AND g.sentence_id = a.sentence_id
                    ORDER BY g.created_at DESC
                ) k
            )
            """, nativeQuery = true)
    List<Long> findIdsBeyondNewestPerSentence(@Param("keepPerSentence") int keepPerSentence);

    /** Xóa theo danh sách ID — dùng sau khi đã thu thập file cần dọn. */
    void deleteAllByIdIn(List<Long> ids);
}
