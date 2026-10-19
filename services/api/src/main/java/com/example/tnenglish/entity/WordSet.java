package com.example.tnenglish.entity;

import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * WordSet = 1 unit / chapter bên trong VocabularySet (ví dụ: "Unit 1 - Family").
 * UI hiển thị "82 word sets • 1452 words" => word_sets là số WordSet trong VocabularySet.
 */
@Entity
@Table(
        name = "word_sets",
        uniqueConstraints = @UniqueConstraint(
                name = "uk_word_set_set_and_order",
                columnNames = {"vocabulary_set_id", "display_order"}
        )
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class WordSet {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    @Column(nullable = false, length = 200)
    String name;

    @Column(length = 500)
    String description;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
            name = "vocabulary_set_id",
            nullable = false,
            foreignKey = @ForeignKey(name = "fk_word_sets_vocabulary_set"))
    VocabularySet vocabularySet;

    @Column(name = "display_order", nullable = false)
    @Builder.Default
    Integer displayOrder = 0;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    Instant updatedAt;

}
