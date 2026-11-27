package com.example.tnenglish.speakingservice.session;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_sessions")
public class SessionEntity {
    @Id
    private UUID id;
    @Column(name = "user_id", nullable = false, length = 64)
    private String userId;
    @Column(name = "scenario_id")
    private UUID scenarioId;
    @Column(name = "scenario_version")
    private Integer scenarioVersion;
    @Column(name = "lesson_mode", nullable = false, length = 20)
    private String lessonMode = "ROLEPLAY";
    @Column(name = "current_question_id", length = 64)
    private String currentQuestionId;
    @Column(name = "voice_name", length = 40)
    private String voiceName;
    @Column(name = "snapshot_json", nullable = false, columnDefinition = "nvarchar(max)")
    private String snapshotJson;
    @Column(nullable = false, length = 8)
    private String level;
    @Column(name = "support_mode", nullable = false, length = 20)
    private String supportMode;
    @Column(name = "planned_seconds", nullable = false)
    private int plannedSeconds;
    @Column(nullable = false, length = 20)
    private String mode;
    @Column(nullable = false, length = 24)
    private String status;
    @Column(nullable = false, length = 20)
    private String purpose = "LEARNER";
    @Column(name = "conversation_version", nullable = false)
    private int conversationVersion = 1;
    @Column(name = "transcript_revision", nullable = false)
    private int transcriptRevision;
    @Column(name = "provider_calls", nullable = false)
    private int providerCalls;
    @Column(name = "deadline_at")
    private Instant deadlineAt;
    @Column(name = "started_at")
    private Instant startedAt;
    @Column(name = "finished_at")
    private Instant finishedAt;
    @Column(name = "end_reason", length = 40)
    private String endReason;
    @Column(name = "hint_count", nullable = false)
    private int hintCount;
    @Column(name = "last_hint_at")
    private Instant lastHintAt;
    @Column(length = 20)
    private String completeness;
    @Column(name = "consent_version", nullable = false, length = 40)
    private String consentVersion;
    @Column(name = "age_confirmed", nullable = false)
    private boolean ageConfirmed;
    @Column(name = "idempotency_key", length = 80)
    private String idempotencyKey;
    @Version
    @Column(name = "row_version", nullable = false)
    private int rowVersion;
    @Column(name = "deleted_at")
    private Instant deletedAt;
    @Column(name = "purged_at")
    private Instant purgedAt;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public UUID getId() { return id; }
    public String getUserId() { return userId; }
    public UUID getScenarioId() { return scenarioId; }
    public Integer getScenarioVersion() { return scenarioVersion; }
    public String getLessonMode() { return lessonMode; }
    public String getCurrentQuestionId() { return currentQuestionId; }
    public String getVoiceName() { return voiceName; }
    public String getSnapshotJson() { return snapshotJson; }
    public String getLevel() { return level; }
    public String getSupportMode() { return supportMode; }
    public int getPlannedSeconds() { return plannedSeconds; }
    public String getMode() { return mode; }
    public String getStatus() { return status; }
    public String getPurpose() { return purpose; }
    public int getConversationVersion() { return conversationVersion; }
    public int getTranscriptRevision() { return transcriptRevision; }
    public int getProviderCalls() { return providerCalls; }
    public Instant getDeadlineAt() { return deadlineAt; }
    public Instant getStartedAt() { return startedAt; }
    public Instant getFinishedAt() { return finishedAt; }
    public String getEndReason() { return endReason; }
    public int getHintCount() { return hintCount; }
    public Instant getLastHintAt() { return lastHintAt; }
    public void setHintCount(int value) { hintCount = value; }
    public void setLastHintAt(Instant value) { lastHintAt = value; }
    public String getCompleteness() { return completeness; }
    public String getConsentVersion() { return consentVersion; }
    public boolean isAgeConfirmed() { return ageConfirmed; }
    public String getIdempotencyKey() { return idempotencyKey; }
    public int getRowVersion() { return rowVersion; }
    public Instant getDeletedAt() { return deletedAt; }
    public Instant getPurgedAt() { return purgedAt; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }

    public void setId(UUID id) { this.id = id; }
    public void setUserId(String userId) { this.userId = userId; }
    public void setScenarioId(UUID scenarioId) { this.scenarioId = scenarioId; }
    public void setScenarioVersion(Integer scenarioVersion) { this.scenarioVersion = scenarioVersion; }
    public void setLessonMode(String lessonMode) { this.lessonMode = lessonMode == null || lessonMode.isBlank() ? "ROLEPLAY" : lessonMode; }
    public void setCurrentQuestionId(String currentQuestionId) { this.currentQuestionId = currentQuestionId; }
    public void setVoiceName(String voiceName) { this.voiceName = voiceName; }
    public void setSnapshotJson(String snapshotJson) { this.snapshotJson = snapshotJson; }
    public void setLevel(String level) { this.level = level; }
    public void setSupportMode(String supportMode) { this.supportMode = supportMode; }
    public void setPlannedSeconds(int plannedSeconds) { this.plannedSeconds = plannedSeconds; }
    public void setMode(String mode) { this.mode = mode; }
    public void setStatus(String status) { this.status = status; }
    public void setPurpose(String purpose) { this.purpose = purpose; }
    public void setConversationVersion(int conversationVersion) { this.conversationVersion = conversationVersion; }
    public void setTranscriptRevision(int transcriptRevision) { this.transcriptRevision = transcriptRevision; }
    public void setProviderCalls(int providerCalls) { this.providerCalls = providerCalls; }
    public void advanceConversation() { this.conversationVersion++; }
    public void setDeadlineAt(Instant deadlineAt) { this.deadlineAt = deadlineAt; }
    public void setStartedAt(Instant startedAt) { this.startedAt = startedAt; }
    public void setFinishedAt(Instant finishedAt) { this.finishedAt = finishedAt; }
    public void setEndReason(String endReason) { this.endReason = endReason; }
    public void setCompleteness(String completeness) { this.completeness = completeness; }
    public void setConsentVersion(String consentVersion) { this.consentVersion = consentVersion; }
    public void setAgeConfirmed(boolean ageConfirmed) { this.ageConfirmed = ageConfirmed; }
    public void setIdempotencyKey(String idempotencyKey) { this.idempotencyKey = idempotencyKey; }
    public void setDeletedAt(Instant deletedAt) { this.deletedAt = deletedAt; }
    public void setPurgedAt(Instant purgedAt) { this.purgedAt = purgedAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
    public void bump() { this.conversationVersion++; }
}
