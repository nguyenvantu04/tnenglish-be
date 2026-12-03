package com.example.tnenglish.authservice.config;

import com.example.tnenglish.authservice.entity.RefreshToken;
import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.RefreshTokenRepository;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.JwtService;
import com.example.tnenglish.authservice.util.CookieUtil;
import com.example.tnenglish.common.exception.AppException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.core.user.OAuth2User;
import org.springframework.security.web.authentication.AuthenticationSuccessHandler;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.time.Instant;
import java.time.temporal.ChronoUnit;

/** Sau login Google: set cookie access + refresh rồi redirect về FE (URL cấu hình được). */
@Component
@RequiredArgsConstructor
public class OAuth2LoginSuccessHandler implements AuthenticationSuccessHandler {
    private final JwtService jwtService;
    private final UserRepository userRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final CookieUtil cookieUtil;

    private final OAuthEndpointPolicy endpoints;

    @Override
    public void onAuthenticationSuccess(HttpServletRequest request, HttpServletResponse response,
            Authentication authentication) throws IOException {
        OAuth2User oAuth2User = (OAuth2User) authentication.getPrincipal();
        String email = oAuth2User.getAttribute("email");

        User user = userRepository.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        if (user.getDeactivatedAt() != null) {
            throw new AppException(AuthErrorCode.USER_DEACTIVATED);
        }

        String refreshToken = jwtService.generateRefreshToken(user);
        refreshTokenRepository.save(RefreshToken.builder()
                .user(user)
                .tokenRefresh(refreshToken)
                .expiresAt(Instant.now().plus(
                        jwtService.getRefreshTokenExpiration(), ChronoUnit.MILLIS))
                .build());
        String accessToken = jwtService.generateAccessToken(user);

        // HttpOnly cookie để chặn leak qua URL/log/Referer; FE gọi /auth/refresh lấy access.
        response.addHeader(HttpHeaders.SET_COOKIE, cookieUtil.createAccessTokenCookie(accessToken, endpoints.isPublicEndpoint(request)).toString());
        response.addHeader(HttpHeaders.SET_COOKIE, cookieUtil.createRefreshTokenCookie(refreshToken, endpoints.isPublicEndpoint(request)).toString());
        // Không giữ session OAuth sau khi đã cấp token.
        if (request.getSession(false) != null) {
            request.getSession(false).invalidate();
        }
        response.sendRedirect(endpoints.frontendCallbackUrl(request));
    }
}
