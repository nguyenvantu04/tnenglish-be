package com.example.tnenglish.shadowingservice.util;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.shadowingservice.exception.ShadowingErrorCode;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/**
 * Lấy userId từ JWT trong SecurityContext. Shadowing-service KHÔNG map bảng users
 * (microservice tách dữ liệu) nên chỉ đọc claim userId, không cần query DB.
 */
@Component
public class CurrentUserIdProvider {

    public String getCurrentUserId() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !(authentication.getPrincipal() instanceof Jwt jwt)) {
            throw new AppException(ShadowingErrorCode.UNAUTHENTICATED);
        }
        String userId = jwt.getClaimAsString("userId");
        if (!StringUtils.hasText(userId)) {
            throw new AppException(ShadowingErrorCode.UNAUTHENTICATED);
        }
        return userId;
    }
}
