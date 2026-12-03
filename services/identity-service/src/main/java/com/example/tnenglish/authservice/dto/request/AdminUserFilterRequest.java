package com.example.tnenglish.authservice.dto.request;

import com.example.tnenglish.authservice.enums.AuthProvider;
import com.example.tnenglish.authservice.enums.Level;
import com.example.tnenglish.authservice.enums.Plan;
import com.example.tnenglish.authservice.enums.Role;

import java.time.Instant;

public record AdminUserFilterRequest(
        String keyword,
        Role role,
        String status,
        Plan plan,
        Level level,
        AuthProvider authProvider,
        Instant fromDate,
        Instant toDate
) {
}
