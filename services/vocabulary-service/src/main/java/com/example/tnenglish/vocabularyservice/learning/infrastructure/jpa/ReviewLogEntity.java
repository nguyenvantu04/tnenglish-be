package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "vocabulary_review_logs")
public class ReviewLogEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "event_id", nullable = false)
    private UUID eventId;
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;
    @Column(name = "vocabulary_id", nullable = false)
    private long vocabularyId;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(nullable = false)
    private int quality;
    @Column(name = "scheduler_version", nullable = false, length = 32)
    private String schedulerVersion;
    @Column(name = "previous_status", length = 20)
    private String previousStatus;
    @Column(name = "next_status", nullable = false, length = 20)
    private String nextStatus;
    @Column(name = "previous_ease", nullable = false)
    private double previousEase;
    @Column(name = "next_ease", nullable = false)
    private double nextEase;
    @Column(name = "previous_interval", nullable = false)
    private int previousInterval;
    @Column(name = "next_interval", nullable = false)
    private int nextInterval;
    @Column(name = "accepted_at", nullable = false)
    private Instant acceptedAt;

    public void setEventId(UUID eventId) { this.eventId = eventId; }
    public void setUserId(String userId) { this.userId = userId; }
    public void setVocabularyId(long vocabularyId) { this.vocabularyId = vocabularyId; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public void setQuality(int quality) { this.quality = quality; }
    public void setSchedulerVersion(String schedulerVersion) { this.schedulerVersion = schedulerVersion; }
    public void setPreviousStatus(String previousStatus) { this.previousStatus = previousStatus; }
    public void setNextStatus(String nextStatus) { this.nextStatus = nextStatus; }
    public void setPreviousEase(double previousEase) { this.previousEase = previousEase; }
    public void setNextEase(double nextEase) { this.nextEase = nextEase; }
    public void setPreviousInterval(int previousInterval) { this.previousInterval = previousInterval; }
    public void setNextInterval(int nextInterval) { this.nextInterval = nextInterval; }
    public void setAcceptedAt(Instant acceptedAt) { this.acceptedAt = acceptedAt; }
}
