package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.AuthProvider;
import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.Role;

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
