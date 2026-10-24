package com.example.tnenglish.dto.response;

/** Bản view số liệu user từ auth-service GET /internal/users/stats. */
public record InternalUserStatsView(
        long totalUsers,
        long activeUsers,
        long newUsersToday,
        long newUsersThisWeek,
        long newUsersThisMonth,
        long activePremiumUsers,
        long expiredPremiumUsers) {
}
