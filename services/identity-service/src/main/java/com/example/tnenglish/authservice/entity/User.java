package com.example.tnenglish.authservice.entity;

import com.example.tnenglish.authservice.enums.AuthProvider;
import com.example.tnenglish.authservice.enums.Level;
import com.example.tnenglish.authservice.enums.Plan;
import com.example.tnenglish.authservice.enums.Role;
import jakarta.persistence.*;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/** Bảng users — di nguyên từ api (schema giữ nguyên, cột plan vẫn tên access_level). */
@Entity
@NoArgsConstructor
@AllArgsConstructor
@Builder
@Getter
@Setter
@FieldDefaults(level = AccessLevel.PRIVATE)
@Table(name = "users")
public class User {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(length = 36)
    String id;
    @Column(nullable = false, unique = true)
    String email;
    @Column(name = "password_hash")
    String passwordHash;
    @Column(name = "user_name", nullable = false, length = 100)
    String userName;
    /** Tên công khai, không dùng làm JWT subject và không cần duy nhất. */
    @Column(name = "display_name", length = 60)
    String displayName;
    @Column(name = "welcome_completed", nullable = false)
    @Builder.Default
    boolean welcomeCompleted = false;
    @Column(name = "avatar_url")
    String avatarUrl;
    @Column(length = 5)
    @Builder.Default
    Level level = Level.A1;

    @Column(name = "daily_goal_minutes")
    @Builder.Default
    Integer dailyGoalMinutes = 15;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    Role role = Role.USER;

    @Enumerated(EnumType.STRING)
    @Column(name = "access_level", nullable = false, length = 20)
    @Builder.Default
    Plan plan = Plan.FREE;

    @Column(name = "premium_started_at")
    Instant premiumStartedAt;

    @Column(name = "premium_expires_at")
    Instant premiumExpiresAt;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    Instant createdAt;
    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    Instant updatedAt;
    @Column(name = "last_login_at")
    Instant lastLoginAt;
    @Column(name = "deactivated_at")
    Instant deactivatedAt;

    /** Tăng nguyên tử khi đổi quyền/khóa để token cũ không sống lại sau mở khóa. */
    @Column(name = "security_version", nullable = false, insertable = false, updatable = false)
    long securityVersion;

    @Enumerated(EnumType.STRING)
    @Column(name = "oauth_provider")
    AuthProvider oauthProvider;

    @Column(name = "oauth_id")
    String oauthId;

    @Column(name = "email_verified")
    @Builder.Default
    Boolean emailVerified = false;

    public boolean hasActivePremium(Instant now) {
        return plan == Plan.PREMIUM
                && premiumExpiresAt != null
                && premiumExpiresAt.isAfter(now);
    }
}
