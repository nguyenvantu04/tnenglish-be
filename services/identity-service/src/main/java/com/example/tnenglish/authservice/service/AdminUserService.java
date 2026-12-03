package com.example.tnenglish.authservice.service;

import com.example.tnenglish.authservice.dto.request.AdminPremiumUpdateRequest;
import com.example.tnenglish.authservice.dto.request.AdminUserFilterRequest;
import com.example.tnenglish.authservice.dto.request.UserRoleUpdateRequest;
import com.example.tnenglish.authservice.dto.response.AdminUserResponse;
import com.example.tnenglish.authservice.dto.response.PageResponse;
import org.springframework.data.domain.Pageable;

public interface AdminUserService {
    PageResponse<AdminUserResponse> listUsers(AdminUserFilterRequest filter, Pageable pageable);

    AdminUserResponse getUserById(String id);

    AdminUserResponse updateUserRole(String id, UserRoleUpdateRequest request);

    AdminUserResponse updateUserPremium(String id, AdminPremiumUpdateRequest request);

    void deleteUser(String id);

    AdminUserResponse reactivateUser(String id);
}
