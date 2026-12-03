package com.example.tnenglish.authservice.controller;

import com.example.tnenglish.authservice.config.AuthAttemptLimiter;
import com.example.tnenglish.authservice.config.OAuthEndpointPolicy;
import com.example.tnenglish.authservice.dto.request.LoginRequest;
import com.example.tnenglish.authservice.dto.request.RegisterRequest;
import com.example.tnenglish.authservice.dto.response.RegisterResponse;
import com.example.tnenglish.authservice.dto.response.ResultTokenResponse;
import com.example.tnenglish.authservice.dto.response.TokenResponse;
import com.example.tnenglish.authservice.service.AuthService;
import com.example.tnenglish.authservice.util.CookieUtil;
import com.example.tnenglish.common.dto.ApiResponse;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseCookie;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.CookieValue;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/auth")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class AuthController {

    AuthService authService;
    CookieUtil cookieUtil;
    AuthAttemptLimiter attemptLimiter;
    OAuthEndpointPolicy endpoints;

    @PostMapping("/login")
    ResponseEntity<ApiResponse<TokenResponse>> login(@RequestBody @Valid LoginRequest request,
            HttpServletRequest httpRequest) {
        attemptLimiter.check(httpRequest);
        ResultTokenResponse result = authService.login(request);
        ResponseCookie cookie = cookieUtil.createRefreshTokenCookie(result.refreshToken(), endpoints.isPublicEndpoint(httpRequest));
        return ResponseEntity.status(HttpStatus.OK)
                .header(HttpHeaders.SET_COOKIE, cookie.toString())
                .body(ApiResponse.success("Đăng nhập thành công", result.tokenResponse()));
    }

    @PostMapping("/register")
    ResponseEntity<ApiResponse<RegisterResponse>> register(@RequestBody @Valid RegisterRequest request,
            HttpServletRequest httpRequest) {
        attemptLimiter.check(httpRequest);
        RegisterResponse response = authService.register(request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Đăng kí thành công", response));
    }

    @PostMapping("/refresh")
    ResponseEntity<ApiResponse<TokenResponse>> refresh(
            @CookieValue(value = "refresh_token", required = false) String request,
            HttpServletRequest httpRequest) {
        ResultTokenResponse response = authService.refresh(request);
        ResponseCookie cookie = cookieUtil.createRefreshTokenCookie(response.refreshToken(), endpoints.isPublicEndpoint(httpRequest));
        return ResponseEntity.ok()
                .header(HttpHeaders.SET_COOKIE, cookie.toString())
                .body(ApiResponse.success("Refresh Token thành công", response.tokenResponse()));
    }

    @PostMapping("/logout")
    ResponseEntity<ApiResponse<Void>> logout(
            @CookieValue(value = "refresh_token", required = false) String request,
            HttpServletRequest httpRequest) {
        ResponseCookie cookie = cookieUtil.deleteRefreshTokenCookie(endpoints.isPublicEndpoint(httpRequest));
        authService.logout(request);
        return ResponseEntity.ok()
                .header(HttpHeaders.SET_COOKIE, cookie.toString())
                .body(ApiResponse.success("Refresh Token thành công"));
    }
}
