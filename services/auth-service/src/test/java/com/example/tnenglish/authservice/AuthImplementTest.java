package com.example.tnenglish.authservice;

import com.example.tnenglish.authservice.dto.request.LoginRequest;
import com.example.tnenglish.authservice.dto.request.RegisterRequest;
import com.example.tnenglish.authservice.dto.response.ResultTokenResponse;
import com.example.tnenglish.authservice.entity.RefreshToken;
import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.enums.Role;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.RefreshTokenRepository;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.JwtService;
import com.example.tnenglish.authservice.service.impl.AuthImplement;
import com.example.tnenglish.common.exception.AppException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.time.Instant;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthImplementTest {

    @Mock UserRepository userRepository;
    @Mock RefreshTokenRepository refreshTokenRepository;
    @Mock JwtService jwtService;

    PasswordEncoder passwordEncoder = new BCryptPasswordEncoder();
    AuthImplement authService;
    User activeUser;

    @BeforeEach
    void setUp() {
        authService = new AuthImplement(userRepository, passwordEncoder, jwtService, refreshTokenRepository);
        activeUser = User.builder()
                .id("user-1").email("a@b.c").userName("tester")
                .passwordHash(passwordEncoder.encode("password1"))
                .role(Role.USER).build();
        org.mockito.Mockito.lenient().when(jwtService.getAccessTokenExpiration()).thenReturn(86_400_000L);
        org.mockito.Mockito.lenient().when(jwtService.getRefreshTokenExpiration()).thenReturn(604_800_000L);
    }

    @Test
    @DisplayName("Login đúng mật khẩu → cấp access + refresh và lưu refresh row")
    void loginSuccessIssuesTokens() {
        when(userRepository.findByEmailIgnoreCase("a@b.c")).thenReturn(Optional.of(activeUser));
        when(jwtService.generateAccessToken(activeUser)).thenReturn("access-jwt");
        when(jwtService.generateRefreshToken(activeUser)).thenReturn("refresh-jwt");

        ResultTokenResponse result = authService.login(new LoginRequest("a@b.c", "password1"));

        assertThat(result.tokenResponse().accessToken()).isEqualTo("access-jwt");
        assertThat(result.refreshToken()).isEqualTo("refresh-jwt");
        verify(refreshTokenRepository).save(any(RefreshToken.class));
    }

    @Test
    @DisplayName("Sai mật khẩu → INVALID_CREDENTIALS, không lưu token")
    void loginWrongPasswordRejected() {
        when(userRepository.findByEmailIgnoreCase("a@b.c")).thenReturn(Optional.of(activeUser));

        assertThatThrownBy(() -> authService.login(new LoginRequest("a@b.c", "wrong-pass")))
                .isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(AuthErrorCode.INVALID_CREDENTIALS);
        verify(refreshTokenRepository, never()).save(any());
    }

    @Test
    @DisplayName("User bị deactivate → từ chối login")
    void deactivatedUserRejected() {
        activeUser.setDeactivatedAt(Instant.now());
        when(userRepository.findByEmailIgnoreCase("a@b.c")).thenReturn(Optional.of(activeUser));

        assertThatThrownBy(() -> authService.login(new LoginRequest("a@b.c", "password1")))
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(AuthErrorCode.INVALID_CREDENTIALS);
    }

    @Test
    @DisplayName("Register trùng email → USER_ALREADY_EXISTS")
    void registerDuplicateEmailRejected() {
        when(userRepository.existsByEmailIgnoreCase("a@b.c")).thenReturn(true);

        assertThatThrownBy(() -> authService.register(new RegisterRequest("a@b.c", "password1", "x")))
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(AuthErrorCode.USER_ALREADY_EXISTS);
    }

    @Test
    @DisplayName("Register chuẩn hóa email và tên trước khi lưu")
    void registerNormalizesEmailAndName() {
        when(userRepository.existsByEmailIgnoreCase("learner@example.com")).thenReturn(false);
        when(userRepository.save(any(User.class))).thenAnswer(invocation -> invocation.getArgument(0));

        authService.register(new RegisterRequest("  Learner@Example.com ", "password1", "  Minh Anh  "));

        verify(userRepository).save(org.mockito.ArgumentMatchers.argThat(user ->
                "learner@example.com".equals(user.getEmail())
                        && "Minh Anh".equals(user.getUserName())
                        && Boolean.FALSE.equals(user.getEmailVerified())));
    }

    @Test
    @DisplayName("Login tìm email sau khi bỏ khoảng trắng và hạ chữ")
    void loginLooksUpNormalizedEmail() {
        when(userRepository.findByEmailIgnoreCase("a@b.c")).thenReturn(Optional.of(activeUser));
        when(jwtService.generateAccessToken(activeUser)).thenReturn("access-jwt");
        when(jwtService.generateRefreshToken(activeUser)).thenReturn("refresh-jwt");

        ResultTokenResponse result = authService.login(new LoginRequest("  A@B.C  ", "password1"));

        assertThat(result.tokenResponse().accessToken()).isEqualTo("access-jwt");
        verify(userRepository).findByEmailIgnoreCase("a@b.c");
    }

    @Test
    @DisplayName("Refresh: rotate — token cũ bị revoke, không dùng lại được")
    void refreshRotatesOldToken() {
        when(jwtService.validateTokenType("refresh-jwt", "refresh")).thenReturn(true);
        when(jwtService.extractSubject("refresh-jwt")).thenReturn("tester");
        RefreshToken existing = RefreshToken.builder()
                .user(activeUser).tokenRefresh("refresh-jwt")
                .expiresAt(Instant.now().plusSeconds(3600)).build();
        when(refreshTokenRepository.findByTokenRefreshAndRevokedFalse("refresh-jwt"))
                .thenReturn(Optional.of(existing));
        when(userRepository.findByUserName("tester")).thenReturn(Optional.of(activeUser));
        when(jwtService.generateAccessToken(activeUser)).thenReturn("access-2");
        when(jwtService.generateRefreshToken(activeUser)).thenReturn("refresh-2");

        ResultTokenResponse result = authService.refresh("refresh-jwt");

        assertThat(existing.isRevoked()).isTrue();
        assertThat(result.refreshToken()).isEqualTo("refresh-2");
        // 2 lần save: revoke token cũ + lưu token mới (rotation).
        verify(refreshTokenRepository, org.mockito.Mockito.times(2)).save(any(RefreshToken.class));
    }

    @Test
    @DisplayName("Refresh bằng token đã revoke → INVALID_TOKEN")
    void refreshReuseRevokedTokenRejected() {
        when(jwtService.validateTokenType("refresh-jwt", "refresh")).thenReturn(true);
        when(jwtService.extractSubject("refresh-jwt")).thenReturn("tester");
        when(refreshTokenRepository.findByTokenRefreshAndRevokedFalse("refresh-jwt"))
                .thenReturn(Optional.empty());

        assertThatThrownBy(() -> authService.refresh("refresh-jwt"))
                .extracting(e -> ((AppException) e).getErrorCode())
                .isEqualTo(AuthErrorCode.INVALID_TOKEN);
    }
}
