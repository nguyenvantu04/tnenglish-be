package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.util.UUID;

/** Bảng outbox để ddl-auto=validate thấy schema. Checkpoint này không publish. */
@Entity
@Table(name = "vocabulary_outbox")
public class VocabularyOutboxEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "event_id", nullable = false)
    private UUID eventId;
    @Column(name = "event_type", nullable = false, length = 120)
    private String eventType;
    @Column(name = "schema_version", nullable = false)
    private int schemaVersion;
    @Column(name = "aggregate_id", nullable = false, length = 80)
    private String aggregateId;
    @JdbcTypeCode(SqlTypes.LONGNVARCHAR)
    @Column(nullable = false)
    private String payload;
    @Column(name = "occurred_at", nullable = false)
    private Instant occurredAt;
    @Column(name = "published_at")
    private Instant publishedAt;
    @Column(nullable = false)
    private int attempts;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public void setEventId(UUID eventId) { this.eventId = eventId; }
    public void setEventType(String eventType) { this.eventType = eventType; }
    public void setSchemaVersion(int schemaVersion) { this.schemaVersion = schemaVersion; }
    public void setAggregateId(String aggregateId) { this.aggregateId = aggregateId; }
    public void setPayload(String payload) { this.payload = payload; }
    public void setOccurredAt(Instant occurredAt) { this.occurredAt = occurredAt; }
    public void setAttempts(int attempts) { this.attempts = attempts; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
