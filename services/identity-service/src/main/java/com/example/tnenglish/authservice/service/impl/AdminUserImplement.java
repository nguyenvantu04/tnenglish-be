package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.dto.request.AdminPremiumUpdateRequest;
import com.example.tnenglish.authservice.dto.request.AdminUserFilterRequest;
import com.example.tnenglish.authservice.dto.request.UserRoleUpdateRequest;
import com.example.tnenglish.authservice.dto.response.AdminUserResponse;
import com.example.tnenglish.authservice.dto.response.PageResponse;
import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.RefreshTokenRepository;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.AdminUserService;
import com.example.tnenglish.authservice.specification.UserSpecification;
import com.example.tnenglish.authservice.util.CurrentUserIdProvider;
import com.example.tnenglish.common.exception.AppException;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;

/** Quản trị user — chuyển nguyên logic từ AdminImplement của api. */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class AdminUserImplement implements AdminUserService {

    UserRepository userRepository;
    RefreshTokenRepository refreshTokenRepository;
    CurrentUserIdProvider currentUserIdProvider;
    PremiumGrantService premiumGrantService;
    UserResponseMapper userResponseMapper;

    @Override
    @Transactional(readOnly = true)
    public PageResponse<AdminUserResponse> listUsers(AdminUserFilterRequest filter, Pageable pageable) {
        Page<User> page = userRepository.findAll(UserSpecification.withFilters(filter), pageable);
        return PageResponse.of(page.map(userResponseMapper::toAdminUserResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public AdminUserResponse getUserById(String id) {
        return userResponseMapper.toAdminUserResponse(findUser(id));
    }

    @Override
    @Transactional
    public AdminUserResponse updateUserRole(String id, UserRoleUpdateRequest request) {
        if (id.equals(currentUserIdProvider.getCurrentUserId())) {
            throw new AppException(AuthErrorCode.CANNOT_CHANGE_OWN_ROLE);
        }
        User user = userRepository.findByIdForUpdate(id)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        if (user.getRole() != request.role()) {
            user.setRole(request.role());
            userRepository.incrementSecurityVersion(id);
            refreshTokenRepository.revokeActiveTokensByUserId(id, Instant.now());
        }
        return userResponseMapper.toAdminUserResponse(userRepository.save(user));
    }

    @Override
    @Transactional
    public AdminUserResponse updateUserPremium(String id, AdminPremiumUpdateRequest request) {
        User user = premiumGrantService.grantPremium(id, request.packageType(), Instant.now());
        return userResponseMapper.toAdminUserResponse(user);
    }

    @Override
    @Transactional
    public void deleteUser(String id) {
        if (id.equals(currentUserIdProvider.getCurrentUserId())) {
            throw new AppException(AuthErrorCode.CANNOT_DEACTIVATE_SELF);
        }
        User user = userRepository.findByIdForUpdate(id)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        Instant now = Instant.now();
        if (user.getDeactivatedAt() == null) {
            user.setDeactivatedAt(now);
            userRepository.incrementSecurityVersion(id);
            userRepository.save(user);
        }
        refreshTokenRepository.revokeActiveTokensByUserId(user.getId(), now);
    }

    @Override
    @Transactional
    public AdminUserResponse reactivateUser(String id) {
        User user = userRepository.findByIdForUpdate(id)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
        if (user.getDeactivatedAt() == null) {
            throw new AppException(AuthErrorCode.USER_NOT_DEACTIVATED);
        }
        user.setDeactivatedAt(null);
        return userResponseMapper.toAdminUserResponse(userRepository.save(user));
    }

    private User findUser(String id) {
        return userRepository.findById(id)
                .orElseThrow(() -> new AppException(AuthErrorCode.USER_NOT_FOUND));
    }
}
