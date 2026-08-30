package com.example.tnenglish.service.impl;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.PremiumPackage;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.repository.UserRepository;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.ZoneId;
import java.time.ZonedDateTime;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class PremiumGrantService {
    private static final ZoneId VIETNAM_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    UserRepository userRepository;

    @Transactional
    public User grantPremium(String userId, PremiumPackage packageType, Instant grantedAt) {
        User user = userRepository.findByIdForUpdate(userId)
                .orElseThrow(() -> new AppException(ErrorCode.USER_NOT_FOUND));
        if (user.getDeactivatedAt() != null) {
            throw new AppException(ErrorCode.USER_DEACTIVATED);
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
