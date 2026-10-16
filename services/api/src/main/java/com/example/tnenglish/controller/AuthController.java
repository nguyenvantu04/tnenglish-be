package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.request.LoginRequest;
import com.example.tnenglish.dto.request.RegisterRequest;
import com.example.tnenglish.dto.response.TokenResponse;
import com.example.tnenglish.dto.response.RegisterResponse;
import com.example.tnenglish.dto.response.ResultTokenResponse;
import com.example.tnenglish.service.interfaces.AuthService;
import com.example.tnenglish.util.CookieUtil;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseCookie;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/auth")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true,level = AccessLevel.PRIVATE)
public class AuthController {

    AuthService authService;
    CookieUtil cookieUtil;

    @PostMapping("/login")
    ResponseEntity<ApiResponse<TokenResponse>> Login(@RequestBody @Valid LoginRequest request){
        ResultTokenResponse resultTokenResponse= authService.login(request);
        ResponseCookie responseCookie = cookieUtil.createRefreshTokenCookie(resultTokenResponse.refreshToken());
        return ResponseEntity.status(HttpStatus.OK)
                .header(HttpHeaders.SET_COOKIE,responseCookie.toString())
                .body
                        (ApiResponse.success("Đăng nhập thành công",
                                resultTokenResponse.tokenResponse())
        );
    }

    @PostMapping("/register")
    ResponseEntity<ApiResponse<RegisterResponse>> Register(@RequestBody @Valid RegisterRequest request){
        RegisterResponse response = authService.register(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(
                ApiResponse.success("Đăng kí thành công",response)
        );
    }
    @PostMapping("/refresh")
    ResponseEntity<ApiResponse<TokenResponse>> Refresh(@CookieValue(value = "refresh_token", required = false) String request){
        ResultTokenResponse response = authService.refresh(request);
        ResponseCookie refreshCookie = cookieUtil.createRefreshTokenCookie(response.refreshToken());
        return ResponseEntity
        .ok()
                .header(HttpHeaders.SET_COOKIE,refreshCookie.toString())
                .body(ApiResponse.success("Refresh Token thành công",response.tokenResponse()));
    }
    @PostMapping("/logout")
    ResponseEntity<ApiResponse<Void>> Logout(@CookieValue(value = "refresh_token", required = false) String request){
        ResponseCookie responseCookie = cookieUtil.deleteRefreshTokenCookie();
        authService.logout(request);
        return ResponseEntity
                .ok()
                .header(HttpHeaders.SET_COOKIE,responseCookie.toString())
                .body(ApiResponse.success("Refresh Token thành công"));
    }
}
