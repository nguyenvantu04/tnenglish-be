package com.example.tnenglish;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.PremiumPackage;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.service.impl.PremiumGrantService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class PremiumGrantServiceTest {
    private static final ZoneId VIETNAM_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    @Mock
    UserRepository userRepository;

    PremiumGrantService premiumGrantService;

    @BeforeEach
    void setUp() {
        premiumGrantService = new PremiumGrantService(userRepository);
        lenient().when(userRepository.save(any(User.class))).thenAnswer(invocation -> invocation.getArgument(0));
    }

    @Test
    void grantPremiumActivatesFreeUserFromGrantTime() {
        Instant grantedAt = LocalDateTime.of(2026, 6, 9, 8, 0, 0)
                .atZone(VIETNAM_ZONE)
                .toInstant();
        User user = user(Plan.FREE, null);
        when(userRepository.findByIdForUpdate(user.getId())).thenReturn(Optional.of(user));

        User result = premiumGrantService.grantPremium(user.getId(), PremiumPackage.ONE_MONTH, grantedAt);

        assertThat(result.getPlan()).isEqualTo(Plan.PREMIUM);
        assertThat(result.getPremiumStartedAt()).isEqualTo(grantedAt);
        assertThat(result.getPremiumExpiresAt()).isEqualTo(
                LocalDateTime.of(2026, 7, 9, 8, 0, 0).atZone(VIETNAM_ZONE).toInstant()
        );
    }

    @Test
    void grantPremiumRejectsDeactivatedUser() {
        User user = user(Plan.FREE, null);
        user.setDeactivatedAt(Instant.now());
        when(userRepository.findByIdForUpdate(user.getId())).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> premiumGrantService.grantPremium(
                user.getId(),
                PremiumPackage.ONE_MONTH,
                Instant.now()
        ))
                .isInstanceOf(AppException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.USER_DEACTIVATED);
    }

    @Test
    void grantPremiumUsesCalendarMonthClampAtMonthEnd() {
        Instant grantedAt = LocalDateTime.of(2026, 1, 31, 8, 0, 0)
                .atZone(VIETNAM_ZONE)
                .toInstant();
        User user = user(Plan.FREE, null);
        when(userRepository.findByIdForUpdate(user.getId())).thenReturn(Optional.of(user));

        premiumGrantService.grantPremium(user.getId(), PremiumPackage.ONE_MONTH, grantedAt);

        assertThat(user.getPremiumExpiresAt()).isEqualTo(
                LocalDateTime.of(2026, 2, 28, 8, 0, 0).atZone(VIETNAM_ZONE).toInstant()
        );
    }

    @Test
    void grantPremiumExtendsActiveUserFromCurrentExpiry() {
        Instant startedAt = LocalDateTime.of(2026, 6, 1, 8, 0, 0)
                .atZone(VIETNAM_ZONE)
                .toInstant();
        Instant currentExpiry = LocalDateTime.of(2026, 7, 1, 8, 0, 0)
                .atZone(VIETNAM_ZONE)
                .toInstant();
        Instant grantedAt = LocalDateTime.of(2026, 6, 9, 8, 0, 0)
                .atZone(VIETNAM_ZONE)
                .toInstant();
        User user = user(Plan.PREMIUM, currentExpiry);
        user.setPremiumStartedAt(startedAt);
        when(userRepository.findByIdForUpdate(user.getId())).thenReturn(Optional.of(user));

        premiumGrantService.grantPremium(user.getId(), PremiumPackage.THREE_MONTHS, grantedAt);

        assertThat(user.getPremiumStartedAt()).isEqualTo(startedAt);
        assertThat(user.getPremiumExpiresAt()).isEqualTo(
                LocalDateTime.of(2026, 10, 1, 8, 0, 0).atZone(VIETNAM_ZONE).toInstant()
        );
    }

    private User user(Plan plan, Instant premiumExpiresAt) {
        User user = new User();
        user.setId("user-1");
        user.setPlan(plan);
        user.setPremiumExpiresAt(premiumExpiresAt);
        return user;
    }
}
