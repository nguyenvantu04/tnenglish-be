package com.example.tnenglish.authservice.util;

import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.common.exception.AppException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/** Đọc userId từ JWT claims — auth sở hữu bảng users nên có thể findById ngay sau đó. */
@Component
public class CurrentUserIdProvider {

    public String getCurrentUserId() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !(authentication.getPrincipal() instanceof Jwt jwt)) {
            throw new AppException(AuthErrorCode.UNAUTHENTICATED);
        }
        String userId = jwt.getClaimAsString("userId");
        if (!StringUtils.hasText(userId)) {
            throw new AppException(AuthErrorCode.UNAUTHENTICATED);
        }
        return userId;
    }
}
