package com.example.tnenglish.authservice.dto.response;

import java.time.Instant;

/** Summary user cho service khác (api) — chỉ expose những field thật sự cần. */
public record InternalUserSummary(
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
}
