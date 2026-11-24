package com.example.tnenglish.speakingservice.usage;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_active_slots")
public class ActiveSlotEntity {
    @Id
    @Column(name = "user_id", length = 64)
    private String userId;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "reserved_until", nullable = false)
    private Instant reservedUntil;

    public String getUserId() { return userId; }
    public UUID getSessionId() { return sessionId; }
    public Instant getReservedUntil() { return reservedUntil; }
    public void setUserId(String userId) { this.userId = userId; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setReservedUntil(Instant reservedUntil) { this.reservedUntil = reservedUntil; }
}
