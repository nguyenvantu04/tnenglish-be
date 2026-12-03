package com.example.tnenglish.authservice.controller;

import com.example.tnenglish.authservice.dto.request.AdminPremiumUpdateRequest;
import com.example.tnenglish.authservice.dto.request.AdminUserFilterRequest;
import com.example.tnenglish.authservice.dto.request.UserRoleUpdateRequest;
import com.example.tnenglish.authservice.dto.response.AdminUserResponse;
import com.example.tnenglish.authservice.dto.response.PageResponse;
import com.example.tnenglish.authservice.enums.AuthProvider;
import com.example.tnenglish.authservice.enums.Level;
import com.example.tnenglish.authservice.enums.Plan;
import com.example.tnenglish.authservice.enums.Role;
import com.example.tnenglish.authservice.service.AdminUserService;
import com.example.tnenglish.common.dto.ApiResponse;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;

@RestController
@RequestMapping("/admin/users")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminUserController {

    AdminUserService adminUserService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<AdminUserResponse>>> list(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Role role,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) Plan plan,
            @RequestParam(required = false) Level level,
            @RequestParam(required = false) AuthProvider authProvider,
            @RequestParam(required = false) Instant fromDate,
            @RequestParam(required = false) Instant toDate,
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        var filter = new AdminUserFilterRequest(
                keyword, role, status, plan, level, authProvider, fromDate, toDate);
        return ResponseEntity.ok(ApiResponse.success(
                "Lấy danh sách người dùng thành công",
                adminUserService.listUsers(filter, pageable)));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<AdminUserResponse>> getById(@PathVariable String id) {
        return ResponseEntity.ok(ApiResponse.success(
                "Lấy người dùng thành công", adminUserService.getUserById(id)));
    }

    @PutMapping("/{id}/role")
    public ResponseEntity<ApiResponse<AdminUserResponse>> updateRole(
            @PathVariable String id,
            @RequestBody @Valid UserRoleUpdateRequest request) {
        return ResponseEntity.ok(ApiResponse.success(
                "Cập nhật vai trò thành công", adminUserService.updateUserRole(id, request)));
    }

    @PutMapping("/{id}/premium")
    public ResponseEntity<ApiResponse<AdminUserResponse>> updatePremium(
            @PathVariable String id,
            @RequestBody @Valid AdminPremiumUpdateRequest request) {
        return ResponseEntity.ok(ApiResponse.success(
                "Cập nhật Premium thành công", adminUserService.updateUserPremium(id, request)));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable String id) {
        adminUserService.deleteUser(id);
        return ResponseEntity.ok(ApiResponse.success("Vô hiệu hoá người dùng thành công"));
    }

    @PutMapping("/{id}/reactivate")
    public ResponseEntity<ApiResponse<AdminUserResponse>> reactivate(@PathVariable String id) {
        return ResponseEntity.ok(ApiResponse.success(
                "Kích hoạt lại người dùng thành công", adminUserService.reactivateUser(id)));
    }
}
