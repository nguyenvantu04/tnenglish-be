package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.Role;
import jakarta.validation.constraints.NotEmpty;

import java.util.Set;

public record BulkUserActionRequest(
        @NotEmpty Set<String> userIds,
        Role role
) {
}
