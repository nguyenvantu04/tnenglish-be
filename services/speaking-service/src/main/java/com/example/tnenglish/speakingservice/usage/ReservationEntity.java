package com.example.tnenglish.speakingservice.usage;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_reservations")
public class ReservationEntity {
    @Id
    private UUID id;
    @Column(name = "user_id", nullable = false, length = 64)
    private String userId;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "period_key", nullable = false, length = 16)
    private String periodKey;
    @Column(name = "reserved_seconds", nullable = false)
    private int reservedSeconds;
    @Column(name = "settled_seconds", nullable = false)
    private int settledSeconds;
    @Column(nullable = false, length = 20)
    private String state = "HELD";
    @Column(name = "policy_version", nullable = false, length = 40)
    private String policyVersion;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public String getUserId() { return userId; }
    public UUID getSessionId() { return sessionId; }
    public String getPeriodKey() { return periodKey; }
    public int getReservedSeconds() { return reservedSeconds; }
    public int getSettledSeconds() { return settledSeconds; }
    public String getState() { return state; }
    public void setId(UUID id) { this.id = id; }
    public void setUserId(String userId) { this.userId = userId; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setPeriodKey(String periodKey) { this.periodKey = periodKey; }
    public void setReservedSeconds(int reservedSeconds) { this.reservedSeconds = reservedSeconds; }
    public void setSettledSeconds(int settledSeconds) { this.settledSeconds = settledSeconds; }
    public void setState(String state) { this.state = state; }
    public void setPolicyVersion(String policyVersion) { this.policyVersion = policyVersion; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
