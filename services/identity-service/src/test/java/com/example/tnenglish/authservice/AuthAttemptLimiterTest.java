package com.example.tnenglish.authservice;

import com.example.tnenglish.authservice.config.AuthAttemptLimiter;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.common.exception.AppException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

import static org.assertj.core.api.Assertions.assertThatThrownBy;

class AuthAttemptLimiterTest {

    @Test
    @DisplayName("Quá 10 lần trong một cửa sổ thì từ chối")
    void blocksAfterTenAttempts() {
        AuthAttemptLimiter limiter = new AuthAttemptLimiter();
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setRemoteAddr("203.0.113.8");

        for (int i = 0; i < AuthAttemptLimiter.MAX_ATTEMPTS; i++) {
            limiter.check(request);
        }

        assertThatThrownBy(() -> limiter.check(request))
                .isInstanceOf(AppException.class)
                .extracting(error -> ((AppException) error).getErrorCode())
                .isEqualTo(AuthErrorCode.TOO_MANY_ATTEMPTS);
    }

    @Test
    @DisplayName("IP khác không bị tính chung số lần thử")
    void countsEachAddressSeparately() {
        AuthAttemptLimiter limiter = new AuthAttemptLimiter();
        MockHttpServletRequest first = new MockHttpServletRequest();
        first.setRemoteAddr("203.0.113.8");
        MockHttpServletRequest second = new MockHttpServletRequest();
        second.setRemoteAddr("203.0.113.9");

        for (int i = 0; i < AuthAttemptLimiter.MAX_ATTEMPTS; i++) {
            limiter.check(first);
        }

        limiter.check(second);
    }
}
