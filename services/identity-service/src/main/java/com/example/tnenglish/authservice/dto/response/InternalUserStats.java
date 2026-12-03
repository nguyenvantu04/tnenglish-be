package com.example.tnenglish.authservice.dto.response;

/** Số liệu user cho admin dashboard của api (gộp qua GET /internal/users/stats). */
public record InternalUserStats(
        long totalUsers,
        long activeUsers,
        long newUsersToday,
        long newUsersThisWeek,
        long newUsersThisMonth,
        long activePremiumUsers,
        long expiredPremiumUsers) {
}
