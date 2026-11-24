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
    Optional<SessionEntity> findFirstByUserIdAndDeletedAtIsNullAndStatusInOrderByUpdatedAtDesc(String userId, List<String> statuses);

    @Query("SELECT s FROM SessionEntity s WHERE s.deletedAt IS NULL AND s.status = 'IN_PROGRESS' AND s.deadlineAt IS NOT NULL AND s.deadlineAt < :now")
    List<SessionEntity> expiredInProgress(Instant now);

    @Query("SELECT s FROM SessionEntity s WHERE s.deletedAt IS NULL AND s.status = 'FINISHING' AND s.finishedAt IS NOT NULL AND s.finishedAt < :cutoff")
    List<SessionEntity> finishingPastGrace(Instant cutoff);

    @Query(value = "DECLARE @result int; EXEC @result = sp_getapplock @Resource = :lockName, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 5000; SELECT @result", nativeQuery = true)
    Integer lockOwner(@Param("lockName") String lockName);
}
