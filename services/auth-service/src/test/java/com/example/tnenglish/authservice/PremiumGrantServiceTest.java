package com.example.tnenglish.authservice;

import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.enums.Plan;
import com.example.tnenglish.authservice.enums.PremiumPackage;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.impl.PremiumGrantService;
import com.example.tnenglish.common.exception.AppException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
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
import static org.mockito.Mockito.when;

/** Port từ api PremiumGrantServiceTest — toán premium giờ thuộc auth-service. */
@ExtendWith(MockitoExtension.class)
class PremiumGrantServiceTest {
    private static final ZoneId VN = ZoneId.of("Asia/Ho_Chi_Minh");

    @Mock UserRepository userRepository;
    PremiumGrantService service;

    @BeforeEach
    void setUp() {
        service = new PremiumGrantService(userRepository);
    }

    private User user(Plan plan, Instant premiumExpiresAt) {
        return User.builder()
                .id("user-1").email("a@b.c").userName("tester")
                .plan(plan).premiumExpiresAt(premiumExpiresAt).build();
    }

    @Test
    @DisplayName("Gói 1 tháng từ FREE: startsAt = now, expiresAt = now + 1 tháng")
    void grantFromFreeStartsNow() {
        Instant grantedAt = LocalDateTime.of(2026, 6, 8, 9, 0, 0).atZone(VN).toInstant();
        when(userRepository.findByIdForUpdate("user-1"))
                .thenReturn(Optional.of(user(Plan.FREE, null)));
        when(userRepository.save(org.mockito.ArgumentMatchers.any(User.class)))
                .thenAnswer(inv -> inv.getArgument(0));

        User saved = service.grantPremium("user-1", PremiumPackage.ONE_MONTH, grantedAt);

        assertThat(saved.getPlan()).isEqualTo(Plan.PREMIUM);
        assertThat(saved.getPremiumStartedAt()).isEqualTo(grantedAt);
        assertThat(saved.getPremiumExpiresAt()).isEqualTo(
                LocalDateTime.of(2026, 7, 8, 9, 0, 0).atZone(VN).toInstant());
    }

    @Test
    @DisplayName("Còn hạn: cộng tiếp từ hạn cũ, giữ startedAt")
    void grantExtendsFromCurrentExpiry() {
        Instant currentExpiry = LocalDateTime.of(2026, 7, 1, 0, 0, 0).atZone(VN).toInstant();
        Instant startedAt = LocalDateTime.of(2026, 6, 1, 0, 0, 0).atZone(VN).toInstant();
        User u = user(Plan.PREMIUM, currentExpiry);
        u.setPremiumStartedAt(startedAt);
        when(userRepository.findByIdForUpdate("user-1")).thenReturn(Optional.of(u));
        when(userRepository.save(org.mockito.ArgumentMatchers.any(User.class)))
                .thenAnswer(inv -> inv.getArgument(0));

        User saved = service.grantPremium("user-1", PremiumPackage.THREE_MONTHS, currentExpiry.minusSeconds(60));

        assertThat(saved.getPremiumExpiresAt()).isEqualTo(
                LocalDateTime.of(2026, 10, 1, 0, 0, 0).atZone(VN).toInstant());
        assertThat(saved.getPremiumStartedAt()).isEqualTo(startedAt);
    }

    @Test
    @DisplayName("User bị deactivate → từ chối cấp premium")
    void deactivatedUserRejected() {
        User u = user(Plan.FREE, null);
        u.setDeactivatedAt(Instant.now());
        when(userRepository.findByIdForUpdate("user-1")).thenReturn(Optional.of(u));

        assertThatThrownBy(() -> service.grantPremium("user-1", PremiumPackage.ONE_MONTH, Instant.now()))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(AuthErrorCode.USER_DEACTIVATED);
    }
}
