package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.AdminPremiumUpdateRequest;
import com.example.tnenglish.dto.request.AdminUserFilterRequest;
import com.example.tnenglish.dto.request.UserRoleUpdateRequest;
import com.example.tnenglish.dto.response.AdminUserResponse;
import com.example.tnenglish.dto.response.PageResponse;
import org.springframework.data.domain.Pageable;

public interface AdminService {

    PageResponse<AdminUserResponse> listUsers(AdminUserFilterRequest filter, Pageable pageable);

    AdminUserResponse getUserById(String id);

    AdminUserResponse updateUserRole(String id, UserRoleUpdateRequest request);

    AdminUserResponse updateUserPremium(String id, AdminPremiumUpdateRequest request);

    void deleteUser(String id);

    AdminUserResponse reactivateUser(String id);
}
