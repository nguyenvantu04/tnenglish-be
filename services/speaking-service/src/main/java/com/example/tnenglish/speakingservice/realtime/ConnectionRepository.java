package com.example.tnenglish.speakingservice.realtime;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ConnectionRepository extends JpaRepository<ConnectionEntity, UUID> {
    Optional<ConnectionEntity> findByIdAndSessionId(UUID id, UUID sessionId);
    Optional<ConnectionEntity> findFirstBySessionIdAndStatusInOrderByCreatedAtDesc(UUID sessionId, List<String> statuses);
    List<ConnectionEntity> findBySessionId(UUID sessionId);
}
