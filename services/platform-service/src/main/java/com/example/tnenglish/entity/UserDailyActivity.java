package com.example.tnenglish.entity;

import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.time.LocalDate;

/**
 * Thống kê hoạt động theo NGÀY của 1 user. 1 user - 1 ngày = 1 row.
 * Phục vụ:
 *  - Đối chiếu dailyGoalMinutes ở User (UI có "Master vocabulary with spaced repetition" + goal).
 *  - Tính streak học liên tục.
 *  - Thống kê tổng số từ học được trong ngày / số phút học.
 */
@Entity
@Table(
        name = "user_daily_activities",
        uniqueConstraints = @UniqueConstraint(
                name = "uk_user_day",
                columnNames = {"user_id", "activity_date"}
        )
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class UserDailyActivity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    /** ID người dùng (khớp users.id bên auth-service) — tham chiếu thuần, không FK. */
    @Column(name = "user_id", nullable = false, length = 36)
    String userId;

    @Column(name = "activity_date", nullable = false)
    LocalDate activityDate;

    @Column(name = "new_words_learned", nullable = false)
    @Builder.Default
    Integer newWordsLearned = 0;

    @Column(name = "words_reviewed", nullable = false)
    @Builder.Default
    Integer wordsReviewed = 0;

    @Column(name = "study_minutes", nullable = false)
    @Builder.Default
    Integer studyMinutes = 0;

    @Column(name = "goal_reached", nullable = false)
    @Builder.Default
    Boolean goalReached = false;

    @Column(name = "checked_in", nullable = false)
    @Builder.Default
    Boolean checkedIn = false;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    Instant updatedAt;
}
