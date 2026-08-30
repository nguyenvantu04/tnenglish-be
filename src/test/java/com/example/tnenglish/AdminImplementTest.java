package com.example.tnenglish;

import com.example.tnenglish.dto.request.AdminPremiumUpdateRequest;
import com.example.tnenglish.dto.request.UserRoleUpdateRequest;
import com.example.tnenglish.dto.response.AdminUserResponse;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.PremiumPackage;
import com.example.tnenglish.enums.Role;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.UserMapper;
import com.example.tnenglish.repository.RefreshTokenRepository;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.service.impl.AdminImplement;
import com.example.tnenglish.service.impl.PremiumGrantService;
import com.example.tnenglish.util.CurrentUserProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AdminImplementTest {
    @Mock
    UserRepository userRepository;
    @Mock
    UserMapper userMapper;
    @Mock
    CurrentUserProvider currentUserProvider;
    @Mock
    RefreshTokenRepository refreshTokenRepository;
    @Mock
    PremiumGrantService premiumGrantService;

    AdminImplement adminService;

    @BeforeEach
    void setUp() {
        adminService = new AdminImplement(
                userRepository,
                userMapper,
                currentUserProvider,
                refreshTokenRepository,
                premiumGrantService
        );
    }

    @Test
    void updateUserPremiumGrantsPackageAndMapsResponse() {
        User user = new User();
        user.setId("target-user");
        user.setPlan(Plan.PREMIUM);
        user.setPremiumExpiresAt(Instant.parse("2026-07-09T01:00:00Z"));
        AdminUserResponse expected = adminUserResponse(user);
        when(premiumGrantService.grantPremium(eq("target-user"), eq(PremiumPackage.ONE_MONTH), any(Instant.class)))
                .thenReturn(user);
        when(userMapper.toAdminUserResponse(user)).thenReturn(expected);

        AdminUserResponse response = adminService.updateUserPremium(
                "target-user",
                new AdminPremiumUpdateRequest(PremiumPackage.ONE_MONTH)
        );

        assertThat(response).isSameAs(expected);
        verify(premiumGrantService).grantPremium(eq("target-user"), eq(PremiumPackage.ONE_MONTH), any(Instant.class));
    }

    @Test
    void updateUserRoleRejectsSelfRoleChange() {
        when(currentUserProvider.getCurrentUserId()).thenReturn("admin-user");

        assertThatThrownBy(() -> adminService.updateUserRole("admin-user", new UserRoleUpdateRequest(Role.USER)))
                .isInstanceOf(AppException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.CANNOT_CHANGE_OWN_ROLE);
        verify(userRepository, never()).save(any(User.class));
    }

    private AdminUserResponse adminUserResponse(User user) {
        return new AdminUserResponse(
                user.getId(),
                "target@example.com",
                "Target User",
                null,
                "A1",
                15,
                "USER",
                user.getPlan().name(),
                user.getPremiumStartedAt(),
                user.getPremiumExpiresAt(),
                user.hasActivePremium(Instant.now()),
                null,
                true,
                null,
                Instant.parse("2026-06-09T01:00:00Z"),
                Instant.parse("2026-06-09T01:00:00Z"),
                null
        );
    }
}
