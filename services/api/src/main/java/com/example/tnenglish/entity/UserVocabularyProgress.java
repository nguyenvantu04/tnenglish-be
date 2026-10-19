package com.example.tnenglish.entity;

import com.example.tnenglish.enums.VocabularyStatus;
import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * Tracker SRS (spaced repetition) cho mỗi (user, vocabulary).
 * Áp dụng thuật toán SM-2:
 *  - easeFactor: hệ số dễ (mặc định 2.5, min 1.3).
 *  - intervalDays: số ngày giữa 2 lần ôn.
 *  - repetitions: số lần đã ôn liên tiếp đạt.
 *  - nextReviewAt: thời điểm tới hạn ôn lại.
 *
 * Các stat ở UI suy ra từ bảng này:
 *  - Words Learned   = số bản ghi có status != NEW.
 *  - Due Today       = số bản ghi tới hạn trước hết ngày hiện tại và status != MASTERED.
 *  - Mastered        = số bản ghi status = MASTERED.
 */
@Entity
@Table(
        name = "user_vocabulary_progress",
        uniqueConstraints = @UniqueConstraint(
                name = "uk_user_vocabulary",
                columnNames = {"user_id", "vocabulary_id"}
        ),
        indexes = {
                @Index(name = "idx_uvp_next_review", columnList = "user_id,next_review_at"),
                @Index(name = "idx_uvp_status", columnList = "user_id,status"),
                @Index(name = "idx_uvp_vocabulary_id", columnList = "vocabulary_id")
        }
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class UserVocabularyProgress {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
            name = "user_id",
            nullable = false,
            foreignKey = @ForeignKey(name = "fk_uvp_user"))
    User user;


    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
            name = "vocabulary_id",
            nullable = false,
            foreignKey = @ForeignKey(name = "fk_uvp_vocabulary"))
    Vocabulary vocabulary;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    VocabularyStatus status = VocabularyStatus.NEW;

    @Column(name = "ease_factor", nullable = false)
    @Builder.Default
    Double easeFactor = 2.5;

    @Column(name = "interval_days", nullable = false)
    @Builder.Default
    Integer intervalDays = 0;

    @Column(nullable = false)
    @Builder.Default
    Integer repetitions = 0;

    @Column(name = "last_reviewed_at")
    Instant lastReviewedAt;

    @Column(name = "next_review_at")
    Instant nextReviewAt;

    @Column(name = "total_correct", nullable = false)
    @Builder.Default
    Integer totalCorrect = 0;

    @Column(name = "total_incorrect", nullable = false)
    @Builder.Default
    Integer totalIncorrect = 0;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    Instant updatedAt;
}
