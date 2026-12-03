package com.example.tnenglish.listening.entity;

import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;

@Entity
@Table(
        name = "dictation_sentences", schema = "dictation",
        indexes = @Index(name = "idx_dictation_sentences_lesson_id", columnList = "lesson_id")
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class DictationSentence {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
            name = "lesson_id",
            nullable = false,
            foreignKey = @ForeignKey(name = "fk_dictation_sentences_lesson"))
    DictationLesson lesson;

    @Column(name = "order_index", nullable = false)
    Integer orderIndex;

    @Column(name = "start_time", nullable = false)
    Double startTime;

    @Column(name = "end_time", nullable = false)
    Double endTime;

    @Column(name = "audio_url", length = 500)
    String audioUrl;

    @Column(nullable = false, length = 2000)
    String transcript;

    /**
     * Mốc thời gian từng CUE (JSON) tạo nên câu này.
     * <p>NULL nếu nguồn caption không cung cấp mốc theo từ. Dùng để giao diện
     * tua đến đúng từ khi người học bấm vào một từ gõ sai.
     */
    @Column(name = "word_timings", columnDefinition = "NVARCHAR(MAX)")
    String wordTimings;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;
}
