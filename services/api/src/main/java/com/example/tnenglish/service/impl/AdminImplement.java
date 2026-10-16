package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.AdminPremiumUpdateRequest;
import com.example.tnenglish.dto.request.AdminUserFilterRequest;
import com.example.tnenglish.dto.request.UserRoleUpdateRequest;
import com.example.tnenglish.dto.response.AdminUserResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.UserMapper;
import com.example.tnenglish.repository.RefreshTokenRepository;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.repository.specification.UserSpecification;
import com.example.tnenglish.service.interfaces.AdminService;
import com.example.tnenglish.util.CurrentUserProvider;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class AdminImplement implements AdminService {

    UserRepository userRepository;
    UserMapper userMapper;
    CurrentUserProvider currentUserProvider;
    RefreshTokenRepository refreshTokenRepository;
    PremiumGrantService premiumGrantService;

    @Override
    @Transactional(readOnly = true)
    public PageResponse<AdminUserResponse> listUsers(AdminUserFilterRequest filter, Pageable pageable) {
        Page<User> page = userRepository.findAll(UserSpecification.withFilters(filter), pageable);
        return PageResponse.of(page.map(userMapper::toAdminUserResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public AdminUserResponse getUserById(String id) {
        User user = userRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.USER_NOT_FOUND));
        return userMapper.toAdminUserResponse(user);
    }

    @Override
    @Transactional
    public AdminUserResponse updateUserRole(String id, UserRoleUpdateRequest request) {
        if (id.equals(currentUserProvider.getCurrentUserId())) {
            throw new AppException(ErrorCode.CANNOT_CHANGE_OWN_ROLE);
        }

        User user = userRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.USER_NOT_FOUND));
        user.setRole(request.role());
        user = userRepository.save(user);
        return userMapper.toAdminUserResponse(user);
    }

    @Override
    @Transactional
    public AdminUserResponse updateUserPremium(String id, AdminPremiumUpdateRequest request) {
        User user = premiumGrantService.grantPremium(id, request.packageType(), Instant.now());
        return userMapper.toAdminUserResponse(user);
    }

    @Override
    @Transactional
    public void deleteUser(String id) {
        if (id.equals(currentUserProvider.getCurrentUserId())) {
            throw new AppException(ErrorCode.CANNOT_DEACTIVATE_SELF);
        }

        User user = userRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.USER_NOT_FOUND));

        Instant now = Instant.now();
        if (user.getDeactivatedAt() == null) {
            user.setDeactivatedAt(now);
            userRepository.save(user);
        }
        refreshTokenRepository.revokeActiveTokensByUserId(user.getId(), now);
    }

    @Override
    @Transactional
    public AdminUserResponse reactivateUser(String id) {
        User user = userRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.USER_NOT_FOUND));

        if (user.getDeactivatedAt() == null) {
            throw new AppException(ErrorCode.USER_NOT_DEACTIVATED);
        }

        user.setDeactivatedAt(null);
        user = userRepository.save(user);
        return userMapper.toAdminUserResponse(user);
    }
}
