package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.Role;
import jakarta.validation.constraints.NotNull;

public record UserRoleUpdateRequest(
        @NotNull(message = "Vai trò không được để trống")
        Role role
) {
}
