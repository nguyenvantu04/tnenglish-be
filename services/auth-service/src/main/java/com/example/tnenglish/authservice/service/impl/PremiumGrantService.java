package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.enums.Plan;
import com.example.tnenglish.authservice.enums.PremiumPackage;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.common.exception.AppException;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.ZoneId;
import java.time.ZonedDateTime;

/** Cấp/gia hạn premium trên bảng users — chuyển nguyên từ api (kèm pessimistic lock). */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class PremiumGrantService {
    private static final ZoneId VIETNAM_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    UserRepository userRepository;

    @Transactional
    public User grantPremium(String userId, PremiumPackage packageType, Instant grantedAt) {
        User user = userRepository.findByIdForUpdate(userId)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        if (user.getDeactivatedAt() != null) {
            throw new AppException(AuthErrorCode.USER_DEACTIVATED);
        }

        boolean activeBefore = user.hasActivePremium(grantedAt);
        Instant baseTime = activeBefore ? user.getPremiumExpiresAt() : grantedAt;
        Instant newExpiresAt = ZonedDateTime.ofInstant(baseTime, VIETNAM_ZONE)
                .plusMonths(packageType.getMonths())
                .toInstant();

        user.setPlan(Plan.PREMIUM);
        if (!activeBefore || user.getPremiumStartedAt() == null) {
            user.setPremiumStartedAt(grantedAt);
        }
        user.setPremiumExpiresAt(newExpiresAt);
        return userRepository.save(user);
    }
}
