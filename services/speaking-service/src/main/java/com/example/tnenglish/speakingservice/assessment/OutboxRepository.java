package com.example.tnenglish.speakingservice.assessment;

import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public interface OutboxRepository extends JpaRepository<OutboxEntity, UUID> {
    List<OutboxEntity> findTop20ByStatusAndNextAttemptAtBeforeOrderByNextAttemptAtAsc(String status, Instant now);
    java.util.Optional<OutboxEntity> findBySessionIdAndTranscriptRevision(UUID sessionId, int transcriptRevision);
    void deleteBySessionId(UUID sessionId);
}
