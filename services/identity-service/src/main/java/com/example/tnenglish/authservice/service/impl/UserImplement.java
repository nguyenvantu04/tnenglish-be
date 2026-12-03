package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.dto.request.ChangePasswordRequest;
import com.example.tnenglish.authservice.dto.request.UserUpdateRequest;
import com.example.tnenglish.authservice.dto.request.WelcomeRequest;
import java.text.Normalizer;
import com.example.tnenglish.authservice.dto.response.UserResponse;
import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.UserService;
import com.example.tnenglish.authservice.util.CurrentUserIdProvider;
import com.example.tnenglish.common.exception.AppException;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

/** Profile + đổi mật khẩu — dời về đúng domain identity (api cũ để ở UserImplement). */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class UserImplement implements UserService {

    UserRepository userRepository;
    PasswordEncoder passwordEncoder;
    CurrentUserIdProvider currentUserIdProvider;
    UserResponseMapper userResponseMapper;

    @Override
    @Transactional(readOnly = true)
    public UserResponse getCurrentUser() {
        return userResponseMapper.toUserResponse(loadCurrentUser());
    }

    @Override
    @Transactional
    public UserResponse updateCurrentUser(UserUpdateRequest request) {
        User user = loadCurrentUserForUpdate();

        // Alias userName chỉ để tương thích form hồ sơ cũ; tuyệt đối không đổi JWT subject.
        String displayName = request.displayName() != null ? request.displayName() : request.userName();
        if (displayName != null) {
            user.setDisplayName(normalizeDisplayName(displayName));
            user.setWelcomeCompleted(true);
        }
        if (request.avatarUrl() != null) {
            user.setAvatarUrl(request.avatarUrl());
        }
        if (request.level() != null) {
            user.setLevel(request.level());
        }
        if (request.dailyGoalMinutes() != null) {
            user.setDailyGoalMinutes(request.dailyGoalMinutes());
        }
        return userResponseMapper.toUserResponse(userRepository.save(user));
    }

    @Override
    @Transactional
    public UserResponse completeWelcome(WelcomeRequest request) {
        User user = loadCurrentUserForUpdate();
        // Idempotent và khóa theo tài khoản: hai tab không ghi đè tên đã xác nhận.
        if (!user.isWelcomeCompleted()) {
            if (!request.skip()) user.setDisplayName(normalizeDisplayName(request.displayName()));
            user.setWelcomeCompleted(true);
            userRepository.save(user);
        }
        return userResponseMapper.toUserResponse(user);
    }

    private static String normalizeDisplayName(String raw) {
        if (raw == null || raw.codePoints().anyMatch(cp -> Character.isISOControl(cp)
                || Character.getType(cp) == Character.FORMAT)) {
            throw new AppException(AuthErrorCode.INVALID_DISPLAY_NAME);
        }
        String value = Normalizer.normalize(raw, Normalizer.Form.NFC).strip().replaceAll("(?U)\\s+", " ");
        int length = value.codePointCount(0, value.length());
        if (length < 2 || length > 30 || value.contains("@") || value.contains("<") || value.contains(">")) {
            throw new AppException(AuthErrorCode.INVALID_DISPLAY_NAME);
        }
        return value;
    }

    private User loadCurrentUserForUpdate() {
        User user = userRepository.findByIdForUpdate(currentUserIdProvider.getCurrentUserId())
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        if (user.getDeactivatedAt() != null) throw new AppException(AuthErrorCode.USER_DEACTIVATED);
        return user;
    }

    @Override
    @Transactional
    public void changePassword(ChangePasswordRequest request) {
        User user = loadCurrentUserForUpdate();

        if (!StringUtils.hasText(user.getPasswordHash())) {
            throw new AppException(AuthErrorCode.PASSWORD_NOT_SET);
        }
        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw new AppException(AuthErrorCode.INVALID_CURRENT_PASSWORD);
        }
        if (passwordEncoder.matches(request.newPassword(), user.getPasswordHash())) {
            throw new AppException(AuthErrorCode.NEW_PASSWORD_SAME_AS_OLD);
        }
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);
    }

    private User loadCurrentUser() {
        return userRepository.findById(currentUserIdProvider.getCurrentUserId())
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
    }
}
