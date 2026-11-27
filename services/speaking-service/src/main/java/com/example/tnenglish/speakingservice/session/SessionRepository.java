package com.example.tnenglish.speakingservice.session;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SessionRepository extends JpaRepository<SessionEntity, UUID> {
    Optional<SessionEntity> findByIdAndUserIdAndDeletedAtIsNull(UUID id, String userId);
    Optional<SessionEntity> findByUserIdAndIdempotencyKeyAndDeletedAtIsNull(String userId, String idempotencyKey);
    Page<SessionEntity> findByUserIdAndDeletedAtIsNullOrderByCreatedAtDesc(String userId, Pageable pageable);
    Page<SessionEntity> findByUserIdAndPurposeAndDeletedAtIsNullOrderByCreatedAtDesc(String userId, String purpose, Pageable pageable);
    Optional<SessionEntity> findFirstByUserIdAndDeletedAtIsNullAndStatusInOrderByUpdatedAtDesc(String userId, List<String> statuses);

    @Query("""
            SELECT s FROM SessionEntity s
            WHERE s.userId = :userId
              AND s.purpose = :purpose
              AND s.deletedAt IS NULL
              AND (:mode IS NULL OR s.mode = :mode)
              AND (:lessonMode IS NULL OR s.lessonMode = :lessonMode)
              AND (:status IS NULL OR s.status = :status)
              AND (:from IS NULL OR s.createdAt >= :from)
              AND (:to IS NULL OR s.createdAt < :to)
            ORDER BY s.createdAt DESC
            """)
    Page<SessionEntity> filterHistory(@Param("userId") String userId,
                                      @Param("purpose") String purpose,
                                      @Param("mode") String mode,
                                      @Param("lessonMode") String lessonMode,
                                      @Param("status") String status,
                                      @Param("from") Instant from,
                                      @Param("to") Instant to,
                                      Pageable pageable);

    @Query("SELECT s FROM SessionEntity s WHERE s.deletedAt IS NULL AND s.status = 'IN_PROGRESS' AND s.deadlineAt IS NOT NULL AND s.deadlineAt < :now")
    List<SessionEntity> expiredInProgress(Instant now);

    @Query("SELECT s FROM SessionEntity s WHERE s.deletedAt IS NULL AND s.status = 'FINISHING' AND s.finishedAt IS NOT NULL AND s.finishedAt < :cutoff")
    List<SessionEntity> finishingPastGrace(Instant cutoff);

    @Query(value = "DECLARE @prime int = (SELECT TOP 1 1 FROM sys.objects WHERE 1=0); DECLARE @result int; EXEC @result = sp_getapplock @Resource = :lockName, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 5000; SELECT @result", nativeQuery = true)
    Integer lockOwner(@Param("lockName") String lockName);
}
