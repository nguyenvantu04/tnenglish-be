package com.example.tnenglish.dictationworker.util;

import com.example.tnenglish.dictationworker.exception.DictationErrorCode;
import com.example.tnenglish.common.exception.AppException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/** Đọc userId từ JWT claims (verify bởi common security auto-config). */
@Component
public class CurrentUserIdProvider {

    public String getCurrentUserId() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !(authentication.getPrincipal() instanceof Jwt jwt)) {
            throw new AppException(DictationErrorCode.UNAUTHENTICATED);
        }
        String userId = jwt.getClaimAsString("userId");
        if (!StringUtils.hasText(userId)) {
            throw new AppException(DictationErrorCode.UNAUTHENTICATED);
        }
        return userId;
    }
}
