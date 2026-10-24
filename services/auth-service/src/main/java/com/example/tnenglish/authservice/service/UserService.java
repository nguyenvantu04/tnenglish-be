package com.example.tnenglish.authservice.service;

import com.example.tnenglish.authservice.dto.request.ChangePasswordRequest;
import com.example.tnenglish.authservice.dto.request.UserUpdateRequest;
import com.example.tnenglish.authservice.dto.response.UserResponse;

public interface UserService {
    UserResponse getCurrentUser();

    UserResponse updateCurrentUser(UserUpdateRequest request);

    void changePassword(ChangePasswordRequest request);
}
