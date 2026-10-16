package com.example.tnenglish.controller;

import com.example.tnenglish.dto.request.AdminPremiumUpdateRequest;
import com.example.tnenglish.dto.request.AdminUserFilterRequest;
import com.example.tnenglish.dto.request.UserRoleUpdateRequest;
import com.example.tnenglish.dto.response.AdminUserResponse;
import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.enums.AuthProvider;
import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.Role;
import com.example.tnenglish.service.interfaces.AdminService;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;

@RestController
@RequestMapping("/admin/users")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminController {

    AdminService adminService;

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
            @ParameterObject
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        var filter = new AdminUserFilterRequest(keyword, role, status, plan, level, authProvider, fromDate, toDate);
        PageResponse<AdminUserResponse> data = adminService.listUsers(filter, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách người dùng thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<AdminUserResponse>> getById(@PathVariable String id) {
        AdminUserResponse data = adminService.getUserById(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy người dùng thành công", data));
    }

    @PutMapping("/{id}/role")
    public ResponseEntity<ApiResponse<AdminUserResponse>> updateRole(
            @PathVariable String id,
            @RequestBody @Valid UserRoleUpdateRequest request) {
        AdminUserResponse data = adminService.updateUserRole(id, request);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật vai trò thành công", data));
    }

    @PutMapping("/{id}/premium")
    public ResponseEntity<ApiResponse<AdminUserResponse>> updatePremium(
            @PathVariable String id,
            @RequestBody @Valid AdminPremiumUpdateRequest request) {
        AdminUserResponse data = adminService.updateUserPremium(id, request);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật Premium thành công", data));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable String id) {
        adminService.deleteUser(id);
        return ResponseEntity.ok(ApiResponse.success("Vô hiệu hoá người dùng thành công"));
    }

    @PutMapping("/{id}/reactivate")
    public ResponseEntity<ApiResponse<AdminUserResponse>> reactivate(@PathVariable String id) {
        AdminUserResponse data = adminService.reactivateUser(id);
        return ResponseEntity.ok(ApiResponse.success("Kích hoạt lại người dùng thành công", data));
    }
}
