package com.example.tnenglish.dto.response;

import java.time.Instant;

/** Bản view của InternalUserSummary từ auth-service (api không map entity User nữa). */
public record InternalUserSummaryView(
        String id,
        String email,
        String userName,
        String avatarUrl,
        String role,
        Integer dailyGoalMinutes,
        String plan,
        Instant premiumExpiresAt,
        Boolean premiumActive,
        Boolean deactivated) {

    public boolean hasPremium() {
        return Boolean.TRUE.equals(premiumActive);
    }
}
