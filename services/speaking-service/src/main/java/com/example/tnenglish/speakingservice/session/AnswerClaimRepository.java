package com.example.tnenglish.speakingservice.session;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface AnswerClaimRepository extends JpaRepository<AnswerClaimEntity, UUID> {
    Optional<AnswerClaimEntity> findBySessionIdAndRequestKey(UUID sessionId, String requestKey);
    Optional<AnswerClaimEntity> findBySessionIdAndStatus(UUID sessionId, String status);
}
