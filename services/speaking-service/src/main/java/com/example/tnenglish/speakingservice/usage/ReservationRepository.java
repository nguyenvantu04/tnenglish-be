package com.example.tnenglish.speakingservice.usage;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.Optional;
import java.util.UUID;

public interface ReservationRepository extends JpaRepository<ReservationEntity, UUID> {
    Optional<ReservationEntity> findBySessionId(UUID sessionId);

    @Query("SELECT COALESCE(SUM(CASE WHEN r.state = 'HELD' THEN r.reservedSeconds ELSE r.settledSeconds END), 0) FROM ReservationEntity r WHERE r.userId = :userId AND r.periodKey = :period AND r.state <> 'RELEASED'")
    int usedSeconds(String userId, String period);
}
