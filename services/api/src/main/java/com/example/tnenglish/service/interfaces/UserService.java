package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.ChangePasswordRequest;
import com.example.tnenglish.dto.request.UserUpdateRequest;
import com.example.tnenglish.dto.response.UserResponse;

public interface UserService {

    UserResponse getCurrentUser();

    UserResponse updateCurrentUser(UserUpdateRequest request);

    void changePassword(ChangePasswordRequest request);
}
