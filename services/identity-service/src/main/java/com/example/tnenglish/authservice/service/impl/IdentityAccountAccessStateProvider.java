package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.common.security.AccountAccessStateProvider;
import lombok.RequiredArgsConstructor;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/** Read committed security state locally; Identity must never call its own HTTP endpoint. */
@Service
@RequiredArgsConstructor
public class IdentityAccountAccessStateProvider implements AccountAccessStateProvider {
    private final JdbcTemplate jdbc;

    @Override
    public AccountAccessState find(String userId) {
        return jdbc.query("SELECT id, role, deactivated_at, security_version FROM dbo.users WHERE id = ?",
                (rs, row) -> new AccountAccessState(rs.getString("id"), rs.getString("role"),
                        rs.getObject("deactivated_at") == null, rs.getLong("security_version")), userId)
                .stream().findFirst().orElse(null);
    }
}
