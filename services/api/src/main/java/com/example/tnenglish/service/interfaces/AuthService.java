package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.LoginRequest;
import com.example.tnenglish.dto.request.RegisterRequest;
import com.example.tnenglish.dto.response.RegisterResponse;
import com.example.tnenglish.dto.response.ResultTokenResponse;

public interface AuthService {
     ResultTokenResponse login(LoginRequest request);
     RegisterResponse register(RegisterRequest request);
     ResultTokenResponse refresh(String refreshToken);
     void logout(String refreshToken);
}
