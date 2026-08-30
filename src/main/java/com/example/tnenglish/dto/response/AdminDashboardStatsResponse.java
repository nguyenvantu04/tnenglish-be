package com.example.tnenglish.dto.response;

public record AdminDashboardStatsResponse(
        long totalUsers,
        long activeUsers,
        long newUsersToday,
        long newUsersThisWeek,
        long newUsersThisMonth,
        long activeUsersToday,
        long totalCategories,
        long totalVocabularySets,
        long publishedVocabularySets,
        long totalWordSets,
        long totalVocabularies,
        long totalWordsLearned,
        long totalWordsMastered,
        long activePremiumUsers,
        long expiredPremiumUsers,
        long premiumPayments,
        long premiumRevenueTotalVnd,
        long premiumPaymentsThisMonth,
        long premiumRevenueThisMonthVnd
) {
}
