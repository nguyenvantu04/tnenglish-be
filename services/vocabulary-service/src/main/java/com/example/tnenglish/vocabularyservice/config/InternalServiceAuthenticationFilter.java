package com.example.tnenglish.vocabularyservice.config;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.List;

/**
 * /internal/** chỉ nhận service token. JWT người dùng không được nâng quyền.
 * Token rỗng thì fail-closed, không có default dev.
 */
public class InternalServiceAuthenticationFilter extends OncePerRequestFilter {
    static final String ROLE = "ROLE_INTERNAL_SERVICE";
    private final String configuredToken;

    public InternalServiceAuthenticationFilter(String configuredToken) {
        this.configuredToken = configuredToken == null ? "" : configuredToken;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
            throws ServletException, IOException {
        String path = request.getRequestURI();
        if (path != null && (path.equals("/internal") || path.startsWith("/internal/"))) {
            String presented = request.getHeader("X-Internal-Token");
            if (matches(presented)) {
                var authentication = new UsernamePasswordAuthenticationToken(
                        "vocabulary-internal",
                        null,
                        List.of(new SimpleGrantedAuthority(ROLE)));
                SecurityContextHolder.getContext().setAuthentication(authentication);
            } else {
                SecurityContextHolder.clearContext();
            }
        }
        filterChain.doFilter(request, response);
    }

    private boolean matches(String presented) {
        if (configuredToken.isBlank() || presented == null) {
            return false;
        }
        return MessageDigest.isEqual(
                configuredToken.getBytes(StandardCharsets.UTF_8),
                presented.getBytes(StandardCharsets.UTF_8));
    }
}
