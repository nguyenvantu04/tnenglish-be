package com.example.tnenglish.vocabularyservice.wordlist.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

import java.time.Instant;

/** Ánh xạ dbo.user_saved_words (dbchangelog 032). */
@Entity
@Table(name = "user_saved_words", uniqueConstraints = @UniqueConstraint(
        name = "UK_usw_user_word", columnNames = {"user_id", "word_normalized"}))
public class SavedWordEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;
    @Column(nullable = false, length = 100)
    private String word;
    @Column(name = "word_normalized", nullable = false, length = 100)
    private String wordNormalized;
    @Column(length = 500)
    private String meaning;
    @Column(length = 255)
    private String pronunciation;
    @Column(name = "part_of_speech", length = 20)
    private String partOfSpeech;
    @Column(name = "audio_url", length = 500)
    private String audioUrl;
    @Column(name = "image_url", length = 500)
    private String imageUrl;
    @Column(length = 1000)
    private String note;
    @Column(name = "context_sentence", length = 1000)
    private String contextSentence;
    @Column(nullable = false, length = 20)
    private String source;
    @Column(name = "source_ref", length = 200)
    private String sourceRef;
    @Column(name = "vocabulary_id")
    private Long vocabularyId;
    @Column(nullable = false)
    private boolean mastered;
    @Column(name = "review_count", nullable = false)
    private int reviewCount;
    @Column(name = "correct_streak", nullable = false)
    private int correctStreak;
    @Column(name = "last_reviewed_at")
    private Instant lastReviewedAt;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected SavedWordEntity() {
    }

    public static SavedWordEntity from(SavedWord word) {
        SavedWordEntity entity = new SavedWordEntity();
        entity.id = word.id();
        entity.apply(word);
        return entity;
    }

    public void apply(SavedWord word) {
        this.userId = word.userId();
        this.word = word.word();
        this.wordNormalized = word.wordNormalized();
        this.meaning = word.meaning();
        this.pronunciation = word.pronunciation();
        this.partOfSpeech = word.partOfSpeech();
        this.audioUrl = word.audioUrl();
        this.imageUrl = word.imageUrl();
        this.note = word.note();
        this.contextSentence = word.contextSentence();
        this.source = word.source();
        this.sourceRef = word.sourceRef();
        this.vocabularyId = word.vocabularyId();
        this.mastered = word.mastered();
        this.reviewCount = word.reviewCount();
        this.correctStreak = word.correctStreak();
        this.lastReviewedAt = word.lastReviewedAt();
        this.createdAt = word.createdAt();
        this.updatedAt = word.updatedAt();
    }

    public SavedWord toDomain() {
        return new SavedWord(id, userId, word, wordNormalized, meaning, pronunciation, partOfSpeech, audioUrl, note,
                contextSentence, source, sourceRef, vocabularyId, mastered, reviewCount, correctStreak,
                lastReviewedAt, createdAt, updatedAt, imageUrl);
    }

    public Long getId() { return id; }
}
