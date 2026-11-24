package com.example.tnenglish.speakingservice.assessment;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface ReportRepository extends JpaRepository<ReportEntity, UUID> {
    Optional<ReportEntity> findFirstBySessionIdOrderByCreatedAtDesc(UUID sessionId);
    Optional<ReportEntity> findBySessionIdAndTranscriptRevisionAndRubricVersion(UUID sessionId, int revision, String rubric);
    void deleteBySessionId(UUID sessionId);
}
