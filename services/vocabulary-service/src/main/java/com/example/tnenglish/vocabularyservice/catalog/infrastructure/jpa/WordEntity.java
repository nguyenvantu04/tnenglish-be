package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;

@Entity
@Table(name = "vocabularies")
public class WordEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(nullable = false, length = 100)
    private String word;
    @Column(nullable = false, length = 255)
    private String meaning;
    @Column(length = 255)
    private String pronunciation;
    @Column(name = "example_sentence", length = 1000)
    private String exampleSentence;
    @Column(name = "audio_url", length = 500)
    private String audioUrl;
    @Column(name = "image_url", length = 500)
    private String imageUrl;
    @Column(name = "part_of_speech", length = 20)
    private String partOfSpeech;
    @Column(length = 20)
    private String level;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "word_set_id", nullable = false)
    private WordSetEntity wordSet;
    @Column(name = "pronunciation_us", length = 255)
    private String pronunciationUs;
    @Column(name = "pronunciation_uk", length = 255)
    private String pronunciationUk;
    @Column(name = "audio_us_url", length = 500)
    private String audioUsUrl;
    @Column(name = "audio_uk_url", length = 500)
    private String audioUkUrl;
    @Column(name = "example_translation", length = 1000)
    private String exampleTranslation;
    @Column(name = "example_audio_url", length = 500)
    private String exampleAudioUrl;
    @Column(name = "definition_en", length = 1000)
    private String definitionEn;
    @JdbcTypeCode(SqlTypes.LONGNVARCHAR)
    @Column(name = "accepted_answers")
    private String acceptedAnswers;
    @JdbcTypeCode(SqlTypes.LONGNVARCHAR)
    @Column(name = "cloze_spans")
    private String clozeSpans;
    @Column(name = "content_version", nullable = false)
    private int contentVersion;
    @Column(name = "created_at")
    private Instant createdAt;
    @Column(name = "updated_at")
    private Instant updatedAt;

    /** Creates only core content; generated identity and objective metadata cannot be supplied. */
    public static WordEntity createCore(WordSetEntity wordSet, String word, String meaning, Instant now) {
        WordEntity row = new WordEntity();
        row.wordSet = java.util.Objects.requireNonNull(wordSet);
        row.word = java.util.Objects.requireNonNull(word);
        row.meaning = java.util.Objects.requireNonNull(meaning);
        row.contentVersion = 1;
        row.createdAt = java.util.Objects.requireNonNull(now);
        row.updatedAt = now;
        return row;
    }

    /** Initializes optional editorial content on a newly created word, never answer metadata. */
    public void initializeContent(String pronunciation, String exampleSentence, String audioUrl, String imageUrl, String partOfSpeech, String level, String pronunciationUs, String pronunciationUk, String audioUsUrl, String audioUkUrl, String exampleTranslation, String exampleAudioUrl, String definitionEn) {
        this.pronunciation = pronunciation;
        this.exampleSentence = exampleSentence;
        this.audioUrl = audioUrl;
        this.imageUrl = imageUrl;
        this.partOfSpeech = partOfSpeech;
        this.level = level;
        this.pronunciationUs = pronunciationUs;
        this.pronunciationUk = pronunciationUk;
        this.audioUsUrl = audioUsUrl;
        this.audioUkUrl = audioUkUrl;
        this.exampleTranslation = exampleTranslation;
        this.exampleAudioUrl = exampleAudioUrl;
        this.definitionEn = definitionEn;
    }

    public Long getId() { return id; }
    public String getWord() { return word; }
    public String getMeaning() { return meaning; }
    public String getPronunciation() { return pronunciation; }
    public String getExampleSentence() { return exampleSentence; }
    public String getAudioUrl() { return audioUrl; }
    public String getImageUrl() { return imageUrl; }
    public String getPartOfSpeech() { return partOfSpeech; }
    /** Compatibility projection; the legacy column is no longer a classification source. */
    public String getLevel() { return wordSet.getCefrLevel(); }
    public WordSetEntity getWordSet() { return wordSet; }
    public String getPronunciationUs() { return pronunciationUs; }
    public String getPronunciationUk() { return pronunciationUk; }
    public String getAudioUsUrl() { return audioUsUrl; }
    public String getAudioUkUrl() { return audioUkUrl; }
    public String getExampleTranslation() { return exampleTranslation; }
    public String getExampleAudioUrl() { return exampleAudioUrl; }
    public String getDefinitionEn() { return definitionEn; }
    public String getAcceptedAnswers() { return acceptedAnswers; }
    public String getClozeSpans() { return clozeSpans; }
    public int getContentVersion() { return contentVersion; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}
