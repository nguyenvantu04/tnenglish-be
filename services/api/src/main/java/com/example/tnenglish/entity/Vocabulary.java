package com.example.tnenglish.entity;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.PartOfSpeech;
import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * Vocabulary = 1 từ vựng cụ thể.
 * Vocabulary thuộc về 1 WordSet (unit), WordSet thuộc về 1 VocabularySet (sách),
 * VocabularySet có nhiều Category (tag).
 */
@Entity
@Table(
        name = "vocabularies",
        indexes = @Index(name = "idx_vocabularies_word_set_id", columnList = "word_set_id")
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class Vocabulary {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    @Column(nullable = false, length = 100)
    String word;

    @Column(nullable = false, length = 255)
    String meaning;

    @Column(length = 255)
    String pronunciation;

    @Column(name = "example_sentence", length = 1000)
    String exampleSentence;

    @Column(name = "audio_url")
    String audioUrl;

    @Column(name = "image_url")
    String imageUrl;

    @Enumerated(EnumType.STRING)
    @Column(name = "part_of_speech", length = 20)
    PartOfSpeech partOfSpeech;

    @Enumerated(EnumType.STRING)
    @Column(length = 20)
    Level level;


    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
            name = "word_set_id",
            nullable = false,
            foreignKey = @ForeignKey(name = "fk_vocabularies_word_set"))
    WordSet wordSet;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    Instant updatedAt;

}
