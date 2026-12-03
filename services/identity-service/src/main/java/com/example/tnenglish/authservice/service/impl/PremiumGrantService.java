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
    @lombok.experimental.NonFinal
    org.springframework.jdbc.core.JdbcTemplate receipts;

    @org.springframework.beans.factory.annotation.Autowired
    void grantReceipts(org.springframework.jdbc.core.JdbcTemplate receipts) { this.receipts = receipts; }

    /** Order receipt and subscription extension commit in the SAME Identity transaction. */
    @Transactional
    public User grantPremiumOnce(String userId, PremiumPackage packageType, Instant grantedAt, String grantKey) {
        if (packageType == null || grantedAt == null || grantKey == null || !grantKey.matches("PAYOS:[a-fA-F0-9-]{36}"))
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.BAD_REQUEST, "PREMIUM_GRANT_INVALID");
        Integer locked = receipts.queryForObject("DECLARE @prime int=(SELECT TOP 1 1 FROM sys.objects WHERE 1=0); DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=?,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=3000; SELECT @r", Integer.class, "premium-grant:" + grantKey);
        if (locked == null || locked < 0) throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "PREMIUM_GRANT_BUSY");
        var rows = receipts.queryForList("SELECT user_id,package_type FROM dbo.premium_grant_receipts WHERE grant_key=?", grantKey);
        if (!rows.isEmpty()) {
            var receipt = rows.getFirst();
            if (!userId.equals(receipt.get("user_id")) || !packageType.name().equals(receipt.get("package_type")))
                throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT, "PREMIUM_GRANT_KEY_REUSED");
            return userRepository.findById(userId).orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        }
        User user = grantPremium(userId, packageType, grantedAt);
        receipts.update("INSERT dbo.premium_grant_receipts(grant_key,user_id,package_type,granted_at,expires_at) VALUES(?,?,?,?,?)",
                grantKey, userId, packageType.name(), java.sql.Timestamp.from(grantedAt), java.sql.Timestamp.from(user.getPremiumExpiresAt()));
        return user;
    }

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
