package com.example.tnenglish.config;

import com.example.tnenglish.entity.RefreshToken;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.repository.RefreshTokenRepository;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.service.interfaces.JwtService;
import com.example.tnenglish.util.CookieUtil;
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

@Component
@RequiredArgsConstructor
public class OAuth2LoginSuccessHandler implements AuthenticationSuccessHandler {
    private final JwtService jwtService;
    private final UserRepository userRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final CookieUtil cookieUtil;

    @Override
    public void onAuthenticationSuccess(HttpServletRequest request, HttpServletResponse response, Authentication authentication) throws IOException {

        OAuth2User oAuth2User = (OAuth2User) authentication.getPrincipal();
        String email = oAuth2User.getAttribute("email");

        User user = userRepository.findByEmailIgnoreCase(email).orElseThrow(() -> new AppException(ErrorCode.USER_NOT_FOUND));
        if (user.getDeactivatedAt() != null) {
            throw new AppException(ErrorCode.USER_DEACTIVATED);
        }

        String refreshToken = jwtService.generateRefreshToken(user);
        RefreshToken refreshTokenEntity = RefreshToken.builder()
                .user(user)
                .tokenRefresh(refreshToken)
                .expiresAt(Instant.now().plus(
                        jwtService.getRefreshTokenExpiration(),
                        ChronoUnit.MILLIS
                ))
                .build();
        String accessToken = jwtService.generateAccessToken(user);
        refreshTokenRepository.save(refreshTokenEntity);
        // Set cả access + refresh vào HttpOnly cookie để chặn leak qua URL/log/Referer.
        // FE sẽ gọi /auth/refresh để lấy access token mới qua cookie-based path.
        response.addHeader(HttpHeaders.SET_COOKIE, cookieUtil.createAccessTokenCookie(accessToken).toString());
        response.addHeader(HttpHeaders.SET_COOKIE, cookieUtil.createRefreshTokenCookie(refreshToken).toString());
        response.sendRedirect("http://localhost:4200/auth/callback");

    }

}
