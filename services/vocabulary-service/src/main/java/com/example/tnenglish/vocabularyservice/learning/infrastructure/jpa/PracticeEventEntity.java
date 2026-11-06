package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "vocabulary_practice_events", uniqueConstraints = @UniqueConstraint(
        name = "UK_vpe_user_event", columnNames = {"user_id", "client_event_id"}))
public class PracticeEventEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "client_event_id", nullable = false)
    private UUID clientEventId;
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "payload_hash", nullable = false, length = 64)
    private String payloadHash;
    @Column(nullable = false, length = 40)
    private String kind;
    @JdbcTypeCode(SqlTypes.LONGNVARCHAR)
    @Column(nullable = false)
    private String receipt;
    @Column(name = "accepted_at", nullable = false)
    private Instant acceptedAt;

    public UUID getClientEventId() { return clientEventId; }
    public void setClientEventId(UUID clientEventId) { this.clientEventId = clientEventId; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public UUID getSessionId() { return sessionId; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public String getPayloadHash() { return payloadHash; }
    public void setPayloadHash(String payloadHash) { this.payloadHash = payloadHash; }
    public String getKind() { return kind; }
    public void setKind(String kind) { this.kind = kind; }
    public String getReceipt() { return receipt; }
    public void setReceipt(String receipt) { this.receipt = receipt; }
    public Instant getAcceptedAt() { return acceptedAt; }
    public void setAcceptedAt(Instant acceptedAt) { this.acceptedAt = acceptedAt; }
}
