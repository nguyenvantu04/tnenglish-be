package com.example.tnenglish.authservice.dto.response;

import java.time.Instant;

public record UserResponse(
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
        Instant createdAt,
        Instant deactivatedAt,
        String displayName,
        Boolean welcomeRequired
) {
}
