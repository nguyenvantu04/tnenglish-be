package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.LoginRequest;
import com.example.tnenglish.dto.request.RegisterRequest;
import com.example.tnenglish.dto.response.RegisterResponse;
import com.example.tnenglish.dto.response.ResultTokenResponse;
import com.example.tnenglish.dto.response.TokenResponse;
import com.example.tnenglish.entity.RefreshToken;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.UserMapper;
import com.example.tnenglish.repository.RefreshTokenRepository;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.service.interfaces.AuthService;
import com.example.tnenglish.service.interfaces.JwtService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import java.time.Instant;
import java.time.temporal.ChronoUnit;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class AuthImplement implements AuthService {

    final UserRepository userRepository;
    final UserMapper userMapper;
    final PasswordEncoder passwordEncoder;
    final JwtService jwtService;
    final RefreshTokenRepository refreshTokenRepository;

    @Override
    public ResultTokenResponse login(LoginRequest request) {
        User user = userRepository.findByEmailIgnoreCase(request.email())
                .orElseThrow(() -> new AppException(ErrorCode.INVALID_CREDENTIALS));
        if (user.getDeactivatedAt() != null) {
            throw new AppException(ErrorCode.INVALID_CREDENTIALS);
        }
        boolean matched = passwordEncoder.matches(request.password(), user.getPasswordHash());
        if (!matched) {
            throw new AppException(ErrorCode.INVALID_CREDENTIALS);
        }
        user.setLastLoginAt(Instant.now());
        userRepository.save(user);
        ResultTokenResponse resultTokenResponse = generateToken(user);
        RefreshToken refreshToken = RefreshToken.builder()
                .user(user)
                .tokenRefresh(resultTokenResponse.refreshToken())
                .expiresAt(Instant.now().plus(
                        jwtService.getRefreshTokenExpiration(),
                        ChronoUnit.MILLIS))
                .build();
        refreshTokenRepository.save(refreshToken);
        return resultTokenResponse;
    }

    @Override
    public RegisterResponse register(RegisterRequest request) {
        if (userRepository.existsByEmailIgnoreCase(request.email())) {
            throw new AppException(ErrorCode.USER_ALREADY_EXISTS);
        }
        User user = userMapper.toUser(request);
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        userRepository.save(user);
        return userMapper.toRegisterResponse(user);
    }

    @Override
    public ResultTokenResponse refresh(String refreshToken) {
        if (!jwtService.validateTokenType(refreshToken, "refresh")) {
            throw new AppException(ErrorCode.INVALID_TOKEN);
        }
        String userName = jwtService.extractSubject(refreshToken);
        RefreshToken existingToken = refreshTokenRepository.findByTokenRefreshAndRevokedFalse(refreshToken)
                .orElseThrow(() -> new AppException(ErrorCode.INVALID_TOKEN));
        if (existingToken.getExpiresAt().isBefore(Instant.now())) {
            throw new AppException(ErrorCode.INVALID_TOKEN);
        }
        existingToken.setRevoked(true);
        existingToken.setRevokedAt(Instant.now());
        refreshTokenRepository.save(existingToken);
        User user = userRepository.findByUserName(userName)
                .orElseThrow(() -> new AppException(ErrorCode.USER_NOT_FOUND));
        if (user.getDeactivatedAt() != null) {
            throw new AppException(ErrorCode.USER_DEACTIVATED);
        }
        ResultTokenResponse resultTokenResponse = generateToken(user);
        RefreshToken newRefreshToken = RefreshToken.builder()
                .user(user)
                .tokenRefresh(resultTokenResponse.refreshToken())
                .expiresAt(Instant.now().plus(
                        jwtService.getRefreshTokenExpiration(),
                        ChronoUnit.MILLIS))
                .build();
        refreshTokenRepository.save(newRefreshToken);
        return resultTokenResponse;
    }

    @Override
    public void logout(String refreshToken) {
        if (!jwtService.validateTokenType(refreshToken, "refresh")) {
            throw new AppException(ErrorCode.INVALID_TOKEN);
        }
        RefreshToken existingToken = refreshTokenRepository.findByTokenRefreshAndRevokedFalse(refreshToken)
                .orElseThrow(() -> new AppException(ErrorCode.INVALID_TOKEN));
        existingToken.setRevokedAt(Instant.now());
        existingToken.setRevoked(true);
        refreshTokenRepository.save(existingToken);
    }

    private ResultTokenResponse generateToken(User user) {
        String accessToken = jwtService.generateAccessToken(user);
        String refreshToken = jwtService.generateRefreshToken(user);
        return new ResultTokenResponse(
                refreshToken,
                new TokenResponse(accessToken, "Bearer", jwtService.getAccessTokenExpiration() / 1000));
    }
}

