package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.AdminDashboardStatsResponse;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.PremiumPaymentStatus;
import com.example.tnenglish.enums.VocabularyStatus;
import com.example.tnenglish.repository.CategoryRepository;
import com.example.tnenglish.repository.PremiumPaymentRepository;
import com.example.tnenglish.repository.UserDailyActivityRepository;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.repository.UserVocabularyProgressRepository;
import com.example.tnenglish.repository.VocabularyRepository;
import com.example.tnenglish.repository.VocabularySetRepository;
import com.example.tnenglish.repository.WordSetRepository;
import com.example.tnenglish.service.interfaces.AdminStatsService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class AdminStatsImplement implements AdminStatsService {

    private static final ZoneId VN_ZONE = ZoneId.of("Asia/Saigon");

    UserRepository userRepository;
    CategoryRepository categoryRepository;
    VocabularySetRepository vocabularySetRepository;
    WordSetRepository wordSetRepository;
    VocabularyRepository vocabularyRepository;
    UserDailyActivityRepository userDailyActivityRepository;
    UserVocabularyProgressRepository userVocabularyProgressRepository;
    PremiumPaymentRepository premiumPaymentRepository;

    @Override
    @Transactional(readOnly = true)
    public AdminDashboardStatsResponse getDashboardStats() {
        Instant now = Instant.now();
        Instant startOfDay = LocalDate.now(VN_ZONE).atStartOfDay(VN_ZONE).toInstant();
        Instant startOfWeek = startOfDay.minus(
                LocalDate.now(VN_ZONE).getDayOfWeek().getValue() - 1, ChronoUnit.DAYS);
        Instant startOfMonth = LocalDate.now(VN_ZONE).withDayOfMonth(1)
                .atStartOfDay(VN_ZONE).toInstant();

        long activePremiumUsers = userRepository
                .countByPlanAndPremiumExpiresAtAfterAndDeactivatedAtIsNull(Plan.PREMIUM, now);
        long expiredPremiumUsers = userRepository.countExpiredOrInvalidPremiumUsers(Plan.PREMIUM, now);
        long premiumPayments = premiumPaymentRepository.countByStatus(PremiumPaymentStatus.PAID);
        long premiumRevenueTotalVnd = safeLong(
                premiumPaymentRepository.sumAmountVndByStatus(PremiumPaymentStatus.PAID));
        long premiumPaymentsThisMonth = premiumPaymentRepository
                .countByStatusAndPaidAtAfter(PremiumPaymentStatus.PAID, startOfMonth);
        long premiumRevenueThisMonthVnd = safeLong(
                premiumPaymentRepository.sumAmountVndByStatusAndPaidAtAfter(PremiumPaymentStatus.PAID, startOfMonth));

        return new AdminDashboardStatsResponse(
                userRepository.count(),
                userRepository.countByDeactivatedAtIsNull(),
                userRepository.countByCreatedAtAfter(startOfDay),
                userRepository.countByCreatedAtAfter(startOfWeek),
                userRepository.countByCreatedAtAfter(startOfMonth),
                userDailyActivityRepository.countDistinctUsersByActivityDate(LocalDate.now(VN_ZONE)),
                categoryRepository.countByRevokedAtIsNull(),
                vocabularySetRepository.countByRevokedAtIsNull(),
                vocabularySetRepository.countByRevokedAtIsNullAndIsPublishedTrue(),
                wordSetRepository.countByRevokedAtIsNull(),
                vocabularyRepository.countByRevokedAtIsNull(),
                userVocabularyProgressRepository.countByStatusNot(VocabularyStatus.NEW),
                userVocabularyProgressRepository.countByStatus(VocabularyStatus.MASTERED),
                activePremiumUsers,
                expiredPremiumUsers,
                premiumPayments,
                premiumRevenueTotalVnd,
                premiumPaymentsThisMonth,
                premiumRevenueThisMonthVnd
        );
    }

    private long safeLong(Long value) {
        return value == null ? 0L : value;
    }
}
