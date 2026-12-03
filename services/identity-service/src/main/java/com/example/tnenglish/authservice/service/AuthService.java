package com.example.tnenglish.authservice.service;

import com.example.tnenglish.authservice.dto.request.LoginRequest;
import com.example.tnenglish.authservice.dto.request.RegisterRequest;
import com.example.tnenglish.authservice.dto.response.RegisterResponse;
import com.example.tnenglish.authservice.dto.response.ResultTokenResponse;

public interface AuthService {
    ResultTokenResponse login(LoginRequest request);

    RegisterResponse register(RegisterRequest request);

    ResultTokenResponse refresh(String refreshToken);

    void logout(String refreshToken);
}
