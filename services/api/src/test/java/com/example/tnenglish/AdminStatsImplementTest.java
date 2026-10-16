package com.example.tnenglish;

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
import com.example.tnenglish.service.impl.AdminStatsImplement;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AdminStatsImplementTest {
    @Mock
    UserRepository userRepository;
    @Mock
    CategoryRepository categoryRepository;
    @Mock
    VocabularySetRepository vocabularySetRepository;
    @Mock
    WordSetRepository wordSetRepository;
    @Mock
    VocabularyRepository vocabularyRepository;
    @Mock
    UserDailyActivityRepository userDailyActivityRepository;
    @Mock
    UserVocabularyProgressRepository userVocabularyProgressRepository;
    @Mock
    PremiumPaymentRepository premiumPaymentRepository;

    AdminStatsImplement adminStatsService;

    @BeforeEach
    void setUp() {
        adminStatsService = new AdminStatsImplement(
                userRepository,
                categoryRepository,
                vocabularySetRepository,
                wordSetRepository,
                vocabularyRepository,
                userDailyActivityRepository,
                userVocabularyProgressRepository,
                premiumPaymentRepository
        );
    }

    @Test
    void getDashboardStatsIncludesPremiumUsersAndPaidRevenue() {
        when(userRepository.count()).thenReturn(120L);
        when(userRepository.countByDeactivatedAtIsNull()).thenReturn(110L);
        when(userRepository.countByCreatedAtAfter(any(Instant.class))).thenReturn(2L, 9L, 25L);
        when(userRepository.countByPlanAndPremiumExpiresAtAfterAndDeactivatedAtIsNull(eq(Plan.PREMIUM), any(Instant.class)))
                .thenReturn(18L);
        when(userRepository.countExpiredOrInvalidPremiumUsers(eq(Plan.PREMIUM), any(Instant.class)))
                .thenReturn(4L);
        when(userDailyActivityRepository.countDistinctUsersByActivityDate(any(LocalDate.class))).thenReturn(32L);
        when(categoryRepository.countByRevokedAtIsNull()).thenReturn(6L);
        when(vocabularySetRepository.countByRevokedAtIsNull()).thenReturn(14L);
        when(vocabularySetRepository.countByRevokedAtIsNullAndIsPublishedTrue()).thenReturn(10L);
        when(wordSetRepository.countByRevokedAtIsNull()).thenReturn(80L);
        when(vocabularyRepository.countByRevokedAtIsNull()).thenReturn(1_200L);
        when(userVocabularyProgressRepository.countByStatusNot(VocabularyStatus.NEW)).thenReturn(9_000L);
        when(userVocabularyProgressRepository.countByStatus(VocabularyStatus.MASTERED)).thenReturn(2_500L);
        when(premiumPaymentRepository.countByStatus(PremiumPaymentStatus.PAID)).thenReturn(30L);
        when(premiumPaymentRepository.sumAmountVndByStatus(PremiumPaymentStatus.PAID)).thenReturn(1_500_000L);
        when(premiumPaymentRepository.countByStatusAndPaidAtAfter(eq(PremiumPaymentStatus.PAID), any(Instant.class))).thenReturn(7L);
        when(premiumPaymentRepository.sumAmountVndByStatusAndPaidAtAfter(eq(PremiumPaymentStatus.PAID), any(Instant.class)))
                .thenReturn(350_000L);

        AdminDashboardStatsResponse stats = adminStatsService.getDashboardStats();

        assertThat(stats.totalUsers()).isEqualTo(120L);
        assertThat(stats.activePremiumUsers()).isEqualTo(18L);
        assertThat(stats.expiredPremiumUsers()).isEqualTo(4L);
        assertThat(stats.premiumPayments()).isEqualTo(30L);
        assertThat(stats.premiumRevenueTotalVnd()).isEqualTo(1_500_000L);
        assertThat(stats.premiumPaymentsThisMonth()).isEqualTo(7L);
        assertThat(stats.premiumRevenueThisMonthVnd()).isEqualTo(350_000L);
        verify(premiumPaymentRepository).countByStatus(PremiumPaymentStatus.PAID);
        verify(premiumPaymentRepository).sumAmountVndByStatus(PremiumPaymentStatus.PAID);
    }
}
