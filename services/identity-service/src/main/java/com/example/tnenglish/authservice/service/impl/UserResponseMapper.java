package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.dto.response.AdminUserResponse;
import com.example.tnenglish.authservice.dto.response.InternalUserSummary;
import com.example.tnenglish.authservice.dto.response.UserResponse;
import com.example.tnenglish.authservice.entity.User;
import org.springframework.stereotype.Component;

import java.time.Instant;

/** Map entity → response DTO (thay MapStruct của api để auth-service không cần processor mapstruct). */
@Component
public class UserResponseMapper {

    public UserResponse toUserResponse(User user) {
        return new UserResponse(
                user.getId(),
                user.getEmail(),
                user.getUserName(),
                user.getAvatarUrl(),
                user.getLevel() == null ? null : user.getLevel().name(),
                user.getDailyGoalMinutes(),
                user.getRole() == null ? null : user.getRole().name(),
                user.getPlan() == null ? null : user.getPlan().name(),
                user.getPremiumStartedAt(),
                user.getPremiumExpiresAt(),
                user.hasActivePremium(Instant.now()),
                user.getCreatedAt(),
                user.getDeactivatedAt(),
                user.getDisplayName(),
                !user.isWelcomeCompleted());
    }

    public AdminUserResponse toAdminUserResponse(User user) {
        return new AdminUserResponse(
                user.getId(),
                user.getEmail(),
                user.getUserName(),
                user.getAvatarUrl(),
                user.getLevel() == null ? null : user.getLevel().name(),
                user.getDailyGoalMinutes(),
                user.getRole() == null ? null : user.getRole().name(),
                user.getPlan() == null ? null : user.getPlan().name(),
                user.getPremiumStartedAt(),
                user.getPremiumExpiresAt(),
                user.hasActivePremium(Instant.now()),
                user.getOauthProvider() == null ? null : user.getOauthProvider().name(),
                user.getEmailVerified(),
                user.getLastLoginAt(),
                user.getCreatedAt(),
                user.getUpdatedAt(),
                user.getDeactivatedAt());
    }

    public InternalUserSummary toInternalSummary(User user) {
        return new InternalUserSummary(
                user.getId(),
                user.getEmail(),
                user.getDisplayName() == null ? "Learner" : user.getDisplayName(),
                user.getAvatarUrl(),
                user.getRole() == null ? null : user.getRole().name(),
                user.getDailyGoalMinutes(),
                user.getPlan() == null ? null : user.getPlan().name(),
                user.getPremiumExpiresAt(),
                user.hasActivePremium(Instant.now()),
                user.getDeactivatedAt() != null);
    }
}
