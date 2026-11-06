package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.learning.SchedulerVersions;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "user_vocabulary_progress", uniqueConstraints = @UniqueConstraint(
        name = "UK_user_vocabulary", columnNames = {"user_id", "vocabulary_id"}))
public class UserVocabularyProgressEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;
    @Column(name = "vocabulary_id", nullable = false)
    private Long vocabularyId;
    @Column(nullable = false, length = 20)
    private String status;
    @Column(name = "ease_factor", nullable = false)
    private double easeFactor;
    @Column(name = "interval_days", nullable = false)
    private int intervalDays;
    @Column(nullable = false)
    private int repetitions;
    @Column(name = "last_reviewed_at")
    private Instant lastReviewedAt;
    @Column(name = "next_review_at")
    private Instant nextReviewAt;
    @Column(name = "total_correct", nullable = false)
    private int totalCorrect;
    @Column(name = "total_incorrect", nullable = false)
    private int totalIncorrect;
    @Column(name = "scheduler_version", nullable = false, length = 32)
    private String schedulerVersion = SchedulerVersions.LEGACY_SM2;
    @Column(nullable = false)
    private int revision;
    @Column(name = "successful_days", nullable = false)
    private int successfulDays;
    @Column(name = "last_scheduled_on")
    private LocalDate lastScheduledOn;
    @Column(name = "created_at")
    private Instant createdAt;
    @Column(name = "updated_at")
    private Instant updatedAt;

    public Long getId() { return id; }
    public String getUserId() { return userId; }
    public Long getVocabularyId() { return vocabularyId; }
    public String getStatus() { return status; }
    public double getEaseFactor() { return easeFactor; }
    public int getIntervalDays() { return intervalDays; }
    public int getRepetitions() { return repetitions; }
    public Instant getNextReviewAt() { return nextReviewAt; }
    public Instant getLastReviewedAt() { return lastReviewedAt; }
    public int getRevision() { return revision; }
    public int getTotalCorrect() { return totalCorrect; }
    public int getTotalIncorrect() { return totalIncorrect; }
    public String getSchedulerVersion() { return schedulerVersion; }
    public void setUserId(String userId) { this.userId = userId; }
    public void setVocabularyId(Long vocabularyId) { this.vocabularyId = vocabularyId; }
    public void setStatus(String status) { this.status = status; }
    public void setEaseFactor(double easeFactor) { this.easeFactor = easeFactor; }
    public void setIntervalDays(int intervalDays) { this.intervalDays = intervalDays; }
    public void setRepetitions(int repetitions) { this.repetitions = repetitions; }
    public void setNextReviewAt(Instant nextReviewAt) { this.nextReviewAt = nextReviewAt; }
    public void setRevision(int revision) { this.revision = revision; }
    public void setTotalCorrect(int totalCorrect) { this.totalCorrect = totalCorrect; }
    public void setTotalIncorrect(int totalIncorrect) { this.totalIncorrect = totalIncorrect; }
    public void setSchedulerVersion(String schedulerVersion) { this.schedulerVersion = schedulerVersion; }
    public void setLastReviewedAt(Instant lastReviewedAt) { this.lastReviewedAt = lastReviewedAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
