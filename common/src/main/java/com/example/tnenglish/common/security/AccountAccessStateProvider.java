package com.example.tnenglish.common.security;

/** Current Identity-owned security state. Implementations must not cache successful checks. */
@FunctionalInterface
public interface AccountAccessStateProvider {
    AccountAccessState find(String userId);

    record AccountAccessState(String userId, String role, boolean active, long securityVersion) { }
}
