package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.ChangePasswordRequest;
import com.example.tnenglish.dto.request.UserUpdateRequest;
import com.example.tnenglish.dto.response.UserResponse;
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.UserMapper;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.service.interfaces.UserService;
import com.example.tnenglish.util.CurrentUserProvider;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class UserImplement implements UserService {

    UserRepository userRepository;
    UserMapper userMapper;
    PasswordEncoder passwordEncoder;
    CurrentUserProvider currentUserProvider;

    @Override
    @Transactional(readOnly = true)
    public UserResponse getCurrentUser() {
        return userMapper.toUserResponse(currentUserProvider.getCurrentUser());
    }

    @Override
    @Transactional
    public UserResponse updateCurrentUser(UserUpdateRequest request) {
        User user = currentUserProvider.getCurrentUser();

        if (StringUtils.hasText(request.userName())
                && !request.userName().equalsIgnoreCase(user.getUserName())
                && userRepository.existsByUserNameIgnoreCase(request.userName())) {
            throw new AppException(ErrorCode.USER_NAME_ALREADY_EXISTS);
        }

        userMapper.updateUser(request, user);
        user = userRepository.save(user);
        return userMapper.toUserResponse(user);
    }

    @Override
    @Transactional
    public void changePassword(ChangePasswordRequest request) {
        User user = currentUserProvider.getCurrentUser();

        if (!StringUtils.hasText(user.getPasswordHash())) {
            throw new AppException(ErrorCode.PASSWORD_NOT_SET);
        }
        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw new AppException(ErrorCode.INVALID_CURRENT_PASSWORD);
        }
        if (passwordEncoder.matches(request.newPassword(), user.getPasswordHash())) {
            throw new AppException(ErrorCode.NEW_PASSWORD_SAME_AS_OLD);
        }

        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);
    }
}
