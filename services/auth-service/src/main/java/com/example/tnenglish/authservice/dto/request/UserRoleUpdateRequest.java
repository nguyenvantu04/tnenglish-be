package com.example.tnenglish.authservice.dto.request;

import com.example.tnenglish.authservice.enums.Role;
import jakarta.validation.constraints.NotNull;

public record UserRoleUpdateRequest(
        @NotNull(message = "Vai trò không được để trống")
        Role role
) {
}
