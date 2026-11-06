package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "vocabulary_practice_sessions")
public class PracticeSessionEntity {
    @Id
    private UUID id;
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;
    @Column(nullable = false, length = 20)
    private String source;
    @Column(name = "source_id")
    private Long sourceId;
    @Column(nullable = false, length = 10)
    private String intent;
    @Column(nullable = false, length = 20)
    private String mode;
    @Column(nullable = false, length = 20)
    private String status;
    @Column(nullable = false)
    private int revision;
    @Column(nullable = false)
    private long seed;
    @Column(name = "scheduler_version", nullable = false, length = 32)
    private String schedulerVersion;
    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;
    @Column(name = "summary_json", length = 200)
    private String summary;
    @Column(name = "reinforcement_count", nullable = false)
    private int reinforcementCount;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getSource() { return source; }
    public void setSource(String source) { this.source = source; }
    public Long getSourceId() { return sourceId; }
    public void setSourceId(Long sourceId) { this.sourceId = sourceId; }
    public String getIntent() { return intent; }
    public void setIntent(String intent) { this.intent = intent; }
    public String getMode() { return mode; }
    public void setMode(String mode) { this.mode = mode; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public int getRevision() { return revision; }
    public void setRevision(int revision) { this.revision = revision; }
    public long getSeed() { return seed; }
    public void setSeed(long seed) { this.seed = seed; }
    public String getSchedulerVersion() { return schedulerVersion; }
    public void setSchedulerVersion(String schedulerVersion) { this.schedulerVersion = schedulerVersion; }
    public Instant getExpiresAt() { return expiresAt; }
    public void setExpiresAt(Instant expiresAt) { this.expiresAt = expiresAt; }
    public String getSummary() { return summary; }
    public void setSummary(String summary) { this.summary = summary; }
    public int getReinforcementCount() { return reinforcementCount; }
    public void setReinforcementCount(int reinforcementCount) { this.reinforcementCount = reinforcementCount; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
