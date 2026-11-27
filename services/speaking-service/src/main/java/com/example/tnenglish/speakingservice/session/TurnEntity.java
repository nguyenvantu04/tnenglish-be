package com.example.tnenglish.speakingservice.session;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_turns")
public class TurnEntity {
    @Id
    private UUID id;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "turn_order", nullable = false)
    private int turnOrder;
    @Column(nullable = false, length = 20)
    private String role;
    @Column(name = "input_mode", nullable = false, length = 20)
    private String inputMode;
    @Column(name = "raw_text", columnDefinition = "nvarchar(max)")
    private String rawText;
    @Column(name = "corrected_text", columnDefinition = "nvarchar(max)")
    private String correctedText;
    @Column(name = "feedback_json", columnDefinition = "nvarchar(max)")
    private String feedbackJson;
    @Column(nullable = false)
    private boolean interrupted;
    @Column(nullable = false)
    private boolean truncated;
    @Column(name = "correlation_id", length = 80)
    private String correlationId;
    @Column(name = "request_key", length = 80)
    private String requestKey;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public UUID getSessionId() { return sessionId; }
    public int getTurnOrder() { return turnOrder; }
    public String getRole() { return role; }
    public String getInputMode() { return inputMode; }
    public String getRawText() { return rawText; }
    public String getCorrectedText() { return correctedText; }
    public String getFeedbackJson() { return feedbackJson; }
    public void setFeedbackJson(String value) { feedbackJson = value; }
    public boolean isInterrupted() { return interrupted; }
    public boolean isTruncated() { return truncated; }
    public String getCorrelationId() { return correlationId; }
    public String getRequestKey() { return requestKey; }
    public Instant getCreatedAt() { return createdAt; }
    public void setId(UUID id) { this.id = id; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setTurnOrder(int turnOrder) { this.turnOrder = turnOrder; }
    public void setRole(String role) { this.role = role; }
    public void setInputMode(String inputMode) { this.inputMode = inputMode; }
    public void setRawText(String rawText) { this.rawText = rawText; }
    public void setCorrectedText(String correctedText) { this.correctedText = correctedText; }
    public void setInterrupted(boolean interrupted) { this.interrupted = interrupted; }
    public void setTruncated(boolean truncated) { this.truncated = truncated; }
    public void setCorrelationId(String correlationId) { this.correlationId = correlationId; }
    public void setRequestKey(String requestKey) { this.requestKey = requestKey; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
