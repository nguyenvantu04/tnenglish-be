package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.dto.request.LoginRequest;
import com.example.tnenglish.authservice.dto.request.RegisterRequest;
import com.example.tnenglish.authservice.dto.response.RegisterResponse;
import com.example.tnenglish.authservice.dto.response.ResultTokenResponse;
import com.example.tnenglish.authservice.dto.response.TokenResponse;
import com.example.tnenglish.authservice.entity.RefreshToken;
import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.RefreshTokenRepository;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.AuthService;
import com.example.tnenglish.authservice.service.JwtService;
import com.example.tnenglish.common.exception.AppException;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;

/** Login/register/refresh/logout — chuyển nguyên logic từ api (refresh rotation giữ y). */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class AuthImplement implements AuthService {

    final UserRepository userRepository;
    final PasswordEncoder passwordEncoder;
    final JwtService jwtService;
    final RefreshTokenRepository refreshTokenRepository;

    @Override
    @Transactional
    public ResultTokenResponse login(LoginRequest request) {
        String email = normalizeEmail(request.email());
        User user = userRepository.findByEmailForUpdate(email)
                .orElseThrow(() -> new AppException(AuthErrorCode.INVALID_CREDENTIALS));
        if (user.getDeactivatedAt() != null) {
            throw new AppException(AuthErrorCode.INVALID_CREDENTIALS);
        }
        boolean matched = passwordEncoder.matches(request.password(), user.getPasswordHash());
        if (!matched) {
            throw new AppException(AuthErrorCode.INVALID_CREDENTIALS);
        }
        user.setLastLoginAt(Instant.now());
        userRepository.save(user);
        return issueTokensAndPersistRefresh(user);
    }

    @Override
    public RegisterResponse register(RegisterRequest request) {
        String email = normalizeEmail(request.email());
        String userName = request.userName().trim();
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new AppException(AuthErrorCode.USER_ALREADY_EXISTS);
        }
        User user = User.builder()
                .email(email)
                .userName(userName)
                .passwordHash(passwordEncoder.encode(request.password()))
                .emailVerified(false)
                .build();
        user = userRepository.save(user);
        return new RegisterResponse(user.getId(), user.getUserName());
    }

    @Override
    @Transactional
    public ResultTokenResponse refresh(String refreshToken) {
        if (!jwtService.validateTokenType(refreshToken, "refresh")) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
        User user = userRepository.findByIdForUpdate(jwtService.getUserId(refreshToken))
                .orElseThrow(() -> new AppException(AuthErrorCode.INVALID_TOKEN));
        // Recheck AFTER taking the same account lock as role/deactivation mutations.
        if (!jwtService.validateTokenType(refreshToken, "refresh")) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
        RefreshToken existingToken = refreshTokenRepository.findByTokenRefreshAndRevokedFalse(refreshToken)
                .orElseThrow(() -> new AppException(AuthErrorCode.INVALID_TOKEN));
        if (existingToken.getExpiresAt().isBefore(Instant.now())) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
        existingToken.setRevoked(true);
        existingToken.setRevokedAt(Instant.now());
        refreshTokenRepository.save(existingToken);
        if (user.getDeactivatedAt() != null) {
            throw new AppException(AuthErrorCode.USER_DEACTIVATED);
        }
        return issueTokensAndPersistRefresh(user);
    }

    @Override
    public void logout(String refreshToken) {
        if (!jwtService.validateTokenType(refreshToken, "refresh")) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
        RefreshToken existingToken = refreshTokenRepository.findByTokenRefreshAndRevokedFalse(refreshToken)
                .orElseThrow(() -> new AppException(AuthErrorCode.INVALID_TOKEN));
        existingToken.setRevokedAt(Instant.now());
        existingToken.setRevoked(true);
        refreshTokenRepository.save(existingToken);
    }

    private ResultTokenResponse issueTokensAndPersistRefresh(User user) {
        String accessToken = jwtService.generateAccessToken(user);
        String refreshToken = jwtService.generateRefreshToken(user);
        refreshTokenRepository.save(RefreshToken.builder()
                .user(user)
                .tokenRefresh(refreshToken)
                .expiresAt(Instant.now().plus(
                        jwtService.getRefreshTokenExpiration(), ChronoUnit.MILLIS))
                .build());
        return new ResultTokenResponse(
                refreshToken,
                new TokenResponse(accessToken, "Bearer", jwtService.getAccessTokenExpiration() / 1000));
    }

    /** Email đăng nhập không phân biệt hoa thường và không giữ khoảng trắng hai đầu. */
    private static String normalizeEmail(String email) {
        return email.trim().toLowerCase();
    }
}
