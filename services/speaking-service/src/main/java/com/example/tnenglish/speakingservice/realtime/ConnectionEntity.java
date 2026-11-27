package com.example.tnenglish.speakingservice.realtime;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_connections")
public class ConnectionEntity {
    @Id
    private UUID id;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(nullable = false, length = 20)
    private String status = "ISSUED";
    @Column(nullable = false, length = 40)
    private String provider;
    @Column(name = "model_name", nullable = false, length = 80)
    private String modelName;
    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;
    @Column(name = "resume_handle", length = 500)
    private String resumeHandle;
    @Column(name = "worker_id")
    private UUID workerId;
    @Column(name = "last_activity_at", nullable = false)
    private Instant lastActivityAt;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public UUID getSessionId() { return sessionId; }
    public String getStatus() { return status; }
    public String getProvider() { return provider; }
    public String getModelName() { return modelName; }
    public Instant getExpiresAt() { return expiresAt; }
    public String getResumeHandle() { return resumeHandle; }
    public UUID getWorkerId() { return workerId; }
    public void setWorkerId(UUID value) { workerId = value; }
    public Instant getLastActivityAt() { return lastActivityAt; }
    public void setId(UUID id) { this.id = id; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setStatus(String status) { this.status = status; }
    public void setProvider(String provider) { this.provider = provider; }
    public void setModelName(String modelName) { this.modelName = modelName; }
    public void setExpiresAt(Instant expiresAt) { this.expiresAt = expiresAt; }
    public void setResumeHandle(String resumeHandle) { this.resumeHandle = resumeHandle; }
    public void setLastActivityAt(Instant lastActivityAt) { this.lastActivityAt = lastActivityAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
