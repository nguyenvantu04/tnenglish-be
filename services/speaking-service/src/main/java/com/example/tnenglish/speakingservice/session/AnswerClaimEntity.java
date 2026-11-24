package com.example.tnenglish.speakingservice.session;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_answer_claims")
public class AnswerClaimEntity {
    @Id
    private UUID id;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "request_key", nullable = false, length = 80)
    private String requestKey;
    @Column(name = "body_hash", nullable = false, length = 64)
    private String bodyHash;
    @Column(nullable = false, length = 20)
    private String status;
    @Column(name = "claim_token", nullable = false)
    private UUID claimToken;
    @Column(name = "lease_until", nullable = false)
    private Instant leaseUntil;
    @Column(name = "user_turn_id")
    private UUID userTurnId;
    @Column(name = "assistant_turn_id")
    private UUID assistantTurnId;
    @Column(name = "response_version")
    private Integer responseVersion;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public UUID getSessionId() { return sessionId; }
    public String getRequestKey() { return requestKey; }
    public String getBodyHash() { return bodyHash; }
    public String getStatus() { return status; }
    public UUID getClaimToken() { return claimToken; }
    public Instant getLeaseUntil() { return leaseUntil; }
    public UUID getUserTurnId() { return userTurnId; }
    public UUID getAssistantTurnId() { return assistantTurnId; }
    public void setId(UUID id) { this.id = id; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setRequestKey(String requestKey) { this.requestKey = requestKey; }
    public void setBodyHash(String bodyHash) { this.bodyHash = bodyHash; }
    public void setStatus(String status) { this.status = status; }
    public void setClaimToken(UUID claimToken) { this.claimToken = claimToken; }
    public void setLeaseUntil(Instant leaseUntil) { this.leaseUntil = leaseUntil; }
    public void setUserTurnId(UUID userTurnId) { this.userTurnId = userTurnId; }
    public Integer getResponseVersion() { return responseVersion; }
    public void setAssistantTurnId(UUID assistantTurnId) { this.assistantTurnId = assistantTurnId; }
    public void setResponseVersion(Integer responseVersion) { this.responseVersion = responseVersion; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
