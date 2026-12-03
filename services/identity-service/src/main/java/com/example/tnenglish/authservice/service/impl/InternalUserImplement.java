package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.dto.response.InternalUserStats;
import com.example.tnenglish.authservice.dto.response.InternalUserSummary;
import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.enums.Plan;
import com.example.tnenglish.authservice.enums.PremiumPackage;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.RefreshTokenRepository;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.InternalUserService;
import com.example.tnenglish.common.exception.AppException;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.List;

import static org.springframework.data.jpa.domain.Specification.where;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class InternalUserImplement implements InternalUserService {

    private static final ZoneId VN_ZONE = ZoneId.of("Asia/Saigon");

    UserRepository userRepository;
    RefreshTokenRepository refreshTokenRepository;
    PremiumGrantService premiumGrantService;
    UserResponseMapper userResponseMapper;

    @Override
    @Transactional(readOnly = true)
    public InternalUserSummary getSummary(String userId) {
        return userResponseMapper.toInternalSummary(findUser(userId));
    }

    @Override
    @Transactional(readOnly = true)
    public List<InternalUserSummary> getBatch(List<String> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return List.of();
        }
        return userRepository.findAllById(userIds).stream()
                .map(userResponseMapper::toInternalSummary)
                .toList();
    }

    @Override
    @Transactional
    public InternalUserSummary grantPremium(String userId, PremiumPackage packageType) {
        return userResponseMapper.toInternalSummary(
                premiumGrantService.grantPremium(userId, packageType, Instant.now()));
    }

    @Override
    @Transactional
    public InternalUserSummary grantPremium(String userId, PremiumPackage packageType, String grantKey) {
        return userResponseMapper.toInternalSummary(
                premiumGrantService.grantPremiumOnce(userId, packageType, Instant.now(), grantKey));
    }

    @Override
    @Transactional
    public void deactivateUser(String userId) {
        User user = userRepository.findByIdForUpdate(userId)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        Instant now = Instant.now();
        if (user.getDeactivatedAt() == null) {
            user.setDeactivatedAt(now);
            userRepository.incrementSecurityVersion(userId);
            userRepository.save(user);
        }
        refreshTokenRepository.revokeActiveTokensByUserId(userId, now);
    }

    @Override
    @Transactional
    public InternalUserSummary reactivateUser(String userId) {
        User user = userRepository.findByIdForUpdate(userId)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        user.setDeactivatedAt(null);
        return userResponseMapper.toInternalSummary(userRepository.save(user));
    }

    @Override
    @Transactional(readOnly = true)
    public InternalUserStats getStats() {
        Instant now = Instant.now();
        Instant startOfDay = LocalDate.now(VN_ZONE).atStartOfDay(VN_ZONE).toInstant();
        Instant startOfWeek = startOfDay.minus(
                LocalDate.now(VN_ZONE).getDayOfWeek().getValue() - 1, ChronoUnit.DAYS);
        Instant startOfMonth = LocalDate.now(VN_ZONE).withDayOfMonth(1)
                .atStartOfDay(VN_ZONE).toInstant();

        return new InternalUserStats(
                userRepository.count(),
                userRepository.countByDeactivatedAtIsNull(),
                userRepository.countByCreatedAtAfter(startOfDay),
                userRepository.countByCreatedAtAfter(startOfWeek),
                userRepository.countByCreatedAtAfter(startOfMonth),
                userRepository.countByPlanAndPremiumExpiresAtAfterAndDeactivatedAtIsNull(Plan.PREMIUM, now),
                userRepository.countExpiredOrInvalidPremiumUsers(Plan.PREMIUM, now));
    }

    private User findUser(String userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
    }
}
