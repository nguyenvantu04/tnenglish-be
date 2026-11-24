package com.example.tnenglish.speakingservice.assessment;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_reports")
public class ReportEntity {
    @Id
    private UUID id;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "transcript_revision", nullable = false)
    private int transcriptRevision;
    @Column(name = "rubric_version", nullable = false, length = 40)
    private String rubricVersion;
    @Column(nullable = false, length = 20)
    private String status;
    @Column(nullable = false, length = 20)
    private String completeness;
    @Column(name = "evidence_sufficient", nullable = false)
    private boolean evidenceSufficient;
    @Column(name = "summary_text", length = 2000)
    private String summaryText;
    @Column(name = "body_json", columnDefinition = "nvarchar(max)")
    private String bodyJson;
    @Column(name = "practice_score")
    private Integer practiceScore;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public UUID getSessionId() { return sessionId; }
    public int getTranscriptRevision() { return transcriptRevision; }
    public String getRubricVersion() { return rubricVersion; }
    public String getStatus() { return status; }
    public String getCompleteness() { return completeness; }
    public boolean isEvidenceSufficient() { return evidenceSufficient; }
    public String getSummaryText() { return summaryText; }
    public String getBodyJson() { return bodyJson; }
    public Integer getPracticeScore() { return practiceScore; }
    public Instant getCreatedAt() { return createdAt; }
    public void setId(UUID id) { this.id = id; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setTranscriptRevision(int transcriptRevision) { this.transcriptRevision = transcriptRevision; }
    public void setRubricVersion(String rubricVersion) { this.rubricVersion = rubricVersion; }
    public void setStatus(String status) { this.status = status; }
    public void setCompleteness(String completeness) { this.completeness = completeness; }
    public void setEvidenceSufficient(boolean evidenceSufficient) { this.evidenceSufficient = evidenceSufficient; }
    public void setSummaryText(String summaryText) { this.summaryText = summaryText; }
    public void setBodyJson(String bodyJson) { this.bodyJson = bodyJson; }
    public void setPracticeScore(Integer practiceScore) { this.practiceScore = practiceScore; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
