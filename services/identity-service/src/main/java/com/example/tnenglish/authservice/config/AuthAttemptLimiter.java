package com.example.tnenglish.authservice.config;

import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.common.exception.AppException;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Component;

import java.util.concurrent.ConcurrentHashMap;

/**
 * Giới hạn thử đăng nhập/đăng ký theo IP, trong bộ nhớ của một instance.
 * Không thay rate limit ở gateway; chỉ chặn brute-force khi auth-service đứng một mình.
 */
@Component
public class AuthAttemptLimiter {

    public static final int MAX_ATTEMPTS = 10;
    static final long WINDOW_MILLIS = 15 * 60 * 1000L;

    private final ConcurrentHashMap<String, Window> windows = new ConcurrentHashMap<>();

    public void check(HttpServletRequest request) {
        String key = clientKey(request);
        long now = System.currentTimeMillis();
        windows.compute(key, (ignored, current) -> {
            Window window = current == null || now - current.startedAtMillis >= WINDOW_MILLIS
                    ? new Window(now, 0)
                    : current;
            if (window.attempts >= MAX_ATTEMPTS) {
                throw new AppException(AuthErrorCode.TOO_MANY_ATTEMPTS);
            }
            window.attempts++;
            return window;
        });
    }

    private static String clientKey(HttpServletRequest request) {
        // Không đọc X-Forwarded-For: client có thể tự gắn header để đổi khóa giới hạn.
        String remote = request.getRemoteAddr();
        return remote == null || remote.isBlank() ? "unknown" : remote;
    }

    private static final class Window {
        private final long startedAtMillis;
        private int attempts;

        private Window(long startedAtMillis, int attempts) {
            this.startedAtMillis = startedAtMillis;
            this.attempts = attempts;
        }
    }
}
