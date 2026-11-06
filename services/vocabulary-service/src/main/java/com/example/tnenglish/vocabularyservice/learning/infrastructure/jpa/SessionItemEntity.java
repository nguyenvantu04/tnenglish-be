package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "vocabulary_session_items", uniqueConstraints = @UniqueConstraint(
        name = "UK_vsi_session_position", columnNames = {"session_id", "queue_position"}))
public class SessionItemEntity {
    @Id
    @Column(name = "occurrence_id")
    private UUID occurrenceId;
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;
    @Column(name = "vocabulary_id", nullable = false)
    private long vocabularyId;
    @Column(name = "queue_position", nullable = false)
    private int queuePosition;
    @Column(nullable = false, length = 20)
    private String state;
    @Column(name = "exposure_count", nullable = false)
    private int exposureCount;
    @Column(name = "expected_progress_revision", nullable = false)
    private int expectedProgressRevision;
    @Column(name = "prompt_word", nullable = false, length = 100)
    private String promptWord;
    @Column(name = "prompt_meaning", nullable = false, length = 255)
    private String promptMeaning;
    @Column(name = "prompt_ipa", length = 255)
    private String promptIpa;
    @Column(name = "prompt_example", length = 1000)
    private String promptExample;
    @Column(name = "prompt_image", length = 500)
    private String promptImage;
    @Column(name = "prompt_audio", length = 500)
    private String promptAudio;
    @Column(nullable = false)
    private boolean premium;
    @Column(nullable = false)
    private boolean published = true;
    @Column(name = "pinned_ease_factor", nullable = false)
    private double pinnedEaseFactor = 2.5;
    @Column(name = "pinned_interval_days", nullable = false)
    private int pinnedIntervalDays;
    @Column(name = "pinned_repetitions", nullable = false)
    private int pinnedRepetitions;
    @Column(name = "pinned_status", nullable = false, length = 20)
    private String pinnedStatus = "NEW";
    @Column(name = "pinned_next_review_at")
    private Instant pinnedNextReviewAt;
    @Column(name = "preview_as_of")
    private Instant previewAsOf;
    @Column(name = "item_mode", length = 20)
    private String itemMode;
    @Column(name = "cloze_prompt", length = 1000)
    private String clozePrompt;
    @Column(name = "check_outcome", length = 20)
    private String checkOutcome;
    @Column(name = "user_answer", length = 255)
    private String userAnswer;

    public UUID getOccurrenceId() { return occurrenceId; }
    public void setOccurrenceId(UUID occurrenceId) { this.occurrenceId = occurrenceId; }
    public UUID getSessionId() { return sessionId; }
    public void setSessionId(UUID sessionId) { this.sessionId = sessionId; }
    public long getVocabularyId() { return vocabularyId; }
    public void setVocabularyId(long vocabularyId) { this.vocabularyId = vocabularyId; }
    public int getQueuePosition() { return queuePosition; }
    public void setQueuePosition(int queuePosition) { this.queuePosition = queuePosition; }
    public String getState() { return state; }
    public void setState(String state) { this.state = state; }
    public int getExposureCount() { return exposureCount; }
    public void setExposureCount(int exposureCount) { this.exposureCount = exposureCount; }
    public int getExpectedProgressRevision() { return expectedProgressRevision; }
    public void setExpectedProgressRevision(int expectedProgressRevision) { this.expectedProgressRevision = expectedProgressRevision; }
    public String getPromptWord() { return promptWord; }
    public void setPromptWord(String promptWord) { this.promptWord = promptWord; }
    public String getPromptMeaning() { return promptMeaning; }
    public void setPromptMeaning(String promptMeaning) { this.promptMeaning = promptMeaning; }
    public String getPromptIpa() { return promptIpa; }
    public void setPromptIpa(String promptIpa) { this.promptIpa = promptIpa; }
    public String getPromptExample() { return promptExample; }
    public void setPromptExample(String promptExample) { this.promptExample = promptExample; }
    public String getPromptImage() { return promptImage; }
    public void setPromptImage(String promptImage) { this.promptImage = promptImage; }
    public String getPromptAudio() { return promptAudio; }
    public void setPromptAudio(String promptAudio) { this.promptAudio = promptAudio; }
    public boolean isPremium() { return premium; }
    public void setPremium(boolean premium) { this.premium = premium; }
    public boolean isPublished() { return published; }
    public void setPublished(boolean published) { this.published = published; }
    public double getPinnedEaseFactor() { return pinnedEaseFactor; }
    public void setPinnedEaseFactor(double pinnedEaseFactor) { this.pinnedEaseFactor = pinnedEaseFactor; }
    public int getPinnedIntervalDays() { return pinnedIntervalDays; }
    public void setPinnedIntervalDays(int pinnedIntervalDays) { this.pinnedIntervalDays = pinnedIntervalDays; }
    public int getPinnedRepetitions() { return pinnedRepetitions; }
    public void setPinnedRepetitions(int pinnedRepetitions) { this.pinnedRepetitions = pinnedRepetitions; }
    public String getPinnedStatus() { return pinnedStatus; }
    public void setPinnedStatus(String pinnedStatus) { this.pinnedStatus = pinnedStatus; }
    public Instant getPinnedNextReviewAt() { return pinnedNextReviewAt; }
    public void setPinnedNextReviewAt(Instant pinnedNextReviewAt) { this.pinnedNextReviewAt = pinnedNextReviewAt; }
    public Instant getPreviewAsOf() { return previewAsOf; }
    public void setPreviewAsOf(Instant previewAsOf) { this.previewAsOf = previewAsOf; }
    public String getItemMode() { return itemMode; }
    public void setItemMode(String itemMode) { this.itemMode = itemMode; }
    public String getClozePrompt() { return clozePrompt; }
    public void setClozePrompt(String clozePrompt) { this.clozePrompt = clozePrompt; }
    public String getCheckOutcome() { return checkOutcome; }
    public void setCheckOutcome(String checkOutcome) { this.checkOutcome = checkOutcome; }
    public String getUserAnswer() { return userAnswer; }
    public void setUserAnswer(String userAnswer) { this.userAnswer = userAnswer; }
}
