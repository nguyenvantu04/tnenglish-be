package com.example.tnenglish.entity;

import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;

@Entity
@Table(
        name = "dictation_results",
        indexes = {
                @Index(name = "idx_dictation_results_sentence_id", columnList = "sentence_id"),
                @Index(name = "idx_dictation_results_user_id", columnList = "user_id")
        }
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class DictationResult {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
            name = "user_id",
            nullable = false,
            foreignKey = @ForeignKey(name = "fk_dictation_results_user"))
    User user;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
            name = "sentence_id",
            nullable = false,
            foreignKey = @ForeignKey(name = "fk_dictation_results_sentence"))
    DictationSentence sentence;

    @Column(name = "user_answer", nullable = false, length = 2000)
    String userAnswer;

    @Column(nullable = false)
    Double accuracy;

    /**
     * Người học đã dùng gợi ý khi làm câu này hay chưa.
     * <p>Câu có {@code assisted = true} KHÔNG được tính là "đã chinh phục":
     * transcript chỉ mở khoá khi điểm tuyệt đối VÀ không dùng gợi ý, tránh
     * việc bấm "Hiện tất cả" rồi nộp để mở khoá đáp án mà không học được gì.
     */
    @Column(name = "assisted", nullable = false)
    boolean assisted;

    @CreationTimestamp
    @Column(name = "completed_at", updatable = false)
    Instant completedAt;
}
