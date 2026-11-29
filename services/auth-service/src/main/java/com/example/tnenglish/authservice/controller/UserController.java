package com.example.tnenglish.authservice.controller;

import com.example.tnenglish.authservice.dto.request.ChangePasswordRequest;
import com.example.tnenglish.authservice.dto.request.UserUpdateRequest;
import com.example.tnenglish.authservice.dto.request.WelcomeRequest;
import com.example.tnenglish.authservice.dto.response.UserResponse;
import com.example.tnenglish.authservice.service.UserService;
import com.example.tnenglish.common.dto.ApiResponse;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/users")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class UserController {

    UserService userService;

    @GetMapping("/me")
    public ResponseEntity<ApiResponse<UserResponse>> getCurrentUser() {
        return ResponseEntity.ok(ApiResponse.success(
                "Lấy thông tin người dùng thành công", userService.getCurrentUser()));
    }

    @PutMapping("/me")
    public ResponseEntity<ApiResponse<UserResponse>> updateCurrentUser(
            @RequestBody @Valid UserUpdateRequest request) {
        return ResponseEntity.ok(ApiResponse.success(
                "Cập nhật thông tin thành công", userService.updateCurrentUser(request)));
    }

    @PutMapping("/me/welcome")
    public ResponseEntity<ApiResponse<UserResponse>> completeWelcome(
            @RequestBody @Valid WelcomeRequest request) {
        return ResponseEntity.ok(ApiResponse.success(
                "Đã ghi nhận lời chào", userService.completeWelcome(request)));
    }

    @PutMapping("/me/password")
    public ResponseEntity<ApiResponse<Void>> changePassword(
            @RequestBody @Valid ChangePasswordRequest request) {
        userService.changePassword(request);
        return ResponseEntity.ok(ApiResponse.success("Đổi mật khẩu thành công"));
    }
}
