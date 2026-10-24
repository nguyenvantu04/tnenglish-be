package com.example.tnenglish.authservice.config;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

/**
 * Bảo vệ /internal/** bằng shared secret header X-Internal-Token (service-to-service).
 * Filter đứng TRƯỚC authorization trong chuỗi security; sai/thiếu token → 401 ngay.
 * Sau này nâng cấp: mTLS hoặc signed request nếu có service ngoài trust domain.
 */
@Slf4j
public class InternalTokenFilter extends OncePerRequestFilter {

    public static final String INTERNAL_TOKEN_HEADER = "X-Internal-Token";

    private final String internalToken;

    public InternalTokenFilter(@Value("${app.internal.token}") String internalToken) {
        this.internalToken = internalToken;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        // Filter CHỈ áp cho /internal/** — các endpoint public (/auth/**, /oauth2/**)
        // và endpoint đã đăng nhập phải đi qua bình thường.
        return !request.getRequestURI().startsWith("/internal/");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
            FilterChain filterChain) throws ServletException, IOException {
        String provided = request.getHeader(INTERNAL_TOKEN_HEADER);
        if (internalToken == null || internalToken.isBlank() || !internalToken.equals(provided)) {
            log.warn("Internal API bị từ chối: thiếu/sai {} từ {}",
                    INTERNAL_TOKEN_HEADER, request.getRemoteAddr());
            response.setStatus(HttpStatus.UNAUTHORIZED.value());
            return;
        }
        filterChain.doFilter(request, response);
    }
}
