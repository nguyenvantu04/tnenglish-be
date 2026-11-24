package com.example.tnenglish.speakingservice.session;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface TurnRepository extends JpaRepository<TurnEntity, UUID> {
    List<TurnEntity> findBySessionIdOrderByTurnOrderAsc(UUID sessionId);
    Optional<TurnEntity> findBySessionIdAndRequestKey(UUID sessionId, String requestKey);
    Optional<TurnEntity> findByIdAndSessionId(UUID id, UUID sessionId);
    int countBySessionId(UUID sessionId);
}
