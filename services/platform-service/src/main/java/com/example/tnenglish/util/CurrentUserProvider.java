package com.example.tnenglish.util;

import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

/**
 * Sau khi tách auth-service, api KHÔNG còn bảng users — userId/role đọc thẳng từ
 * JWT claims (đã verify chữ ký); dữ liệu profile/premium/deactivated (nếu cần)
 * lấy qua AuthApiClient có cache ngắn. Không còn round-trip DB mỗi request.
 */
@Component
public class CurrentUserProvider {

    public String getCurrentUserId() {
        Jwt jwt = currentJwt();
        String userId = jwt.getClaimAsString("userId");
        if (!StringUtils.hasText(userId)) {
            throw new AppException(ErrorCode.UNAUTHENTICATED);
        }
        return userId;
    }

    /** Role từ token — ADMIN check không cần gọi service nào. */
    public String getCurrentRole() {
        return currentJwt().getClaimAsString("role");
    }

    private Jwt currentJwt() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !(authentication.getPrincipal() instanceof Jwt jwt)) {
            throw new AppException(ErrorCode.UNAUTHENTICATED);
        }
        return jwt;
    }
}
