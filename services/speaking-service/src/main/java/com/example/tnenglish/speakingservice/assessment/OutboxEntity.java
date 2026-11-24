package com.example.tnenglish.speakingservice.assessment;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_outbox")
public class OutboxEntity {
    @Id
    private UUID id;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "transcript_revision", nullable = false)
    private int transcriptRevision;
    @Column(nullable = false, length = 20)
    private String status = "PENDING";
    @Column(nullable = false)
    private int attempts;
    @Column(name = "next_attempt_at", nullable = false)
    private Instant nextAttemptAt;
    @Column(name = "last_error", length = 300)
    private String lastError;
    @Column(name = "claim_token")
    private UUID claimToken;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public UUID getSessionId() { return sessionId; }
    public int getTranscriptRevision() { return transcriptRevision; }
    public String getStatus() { return status; }
    public int getAttempts() { return attempts; }
    public Instant getNextAttemptAt() { return nextAttemptAt; }
    public void setId(UUID id) { this.id = id; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setTranscriptRevision(int transcriptRevision) { this.transcriptRevision = transcriptRevision; }
    public void setStatus(String status) { this.status = status; }
    public void setAttempts(int attempts) { this.attempts = attempts; }
    public void setNextAttemptAt(Instant nextAttemptAt) { this.nextAttemptAt = nextAttemptAt; }
    public void setLastError(String lastError) { this.lastError = lastError; }
    public UUID getClaimToken() { return claimToken; }
    public void setClaimToken(UUID claimToken) { this.claimToken = claimToken; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
