package com.example.tnenglish.authservice.dto.response;

import java.time.Instant;

public record AdminUserResponse(
        String id,
        String email,
        String userName,
        String avatarUrl,
        String level,
        Integer dailyGoalMinutes,
        String role,
        String plan,
        Instant premiumStartedAt,
        Instant premiumExpiresAt,
        Boolean premiumActive,
        String oauthProvider,
        Boolean emailVerified,
        Instant lastLoginAt,
        Instant createdAt,
        Instant updatedAt,
        Instant deactivatedAt
) {
}
