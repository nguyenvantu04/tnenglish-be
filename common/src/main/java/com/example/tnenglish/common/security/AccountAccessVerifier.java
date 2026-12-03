package com.example.tnenglish.common.security;

import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.Jwt;

/** Re-check committed Identity state after signature/time validation, without a positive cache. */
public final class AccountAccessVerifier {
    private final AccountAccessStateProvider states;

    public AccountAccessVerifier(AccountAccessStateProvider states) {
        this.states = states;
    }

    public void verify(Jwt jwt) {
        verify(jwt, "access");
    }

    /** Identity also checks refresh claims against the same committed version. */
    public void verify(Jwt jwt, String expectedType) {
        try {
            String userId = jwt.getClaimAsString("userId");
            String role = jwt.getClaimAsString("role");
            if (userId == null || !userId.matches("[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}")
                    || !("USER".equals(role) || "ADMIN".equals(role))
                    || !("access".equals(expectedType) || "refresh".equals(expectedType))
                    || !expectedType.equals(jwt.getClaimAsString("tokenType"))
                    || !"tnenglish".equals(jwt.getClaimAsString("iss"))) {
                throw new BadJwtException("Invalid access token claims");
            }
            Object versionClaim = jwt.getClaims().get("securityVersion");
            // Legacy tokens are version zero; the first security change invalidates them too.
            long version = versionClaim == null ? 0 : Long.parseLong(versionClaim.toString());
            var state = states.find(userId);
            if (version < 0 || state == null || !userId.equalsIgnoreCase(state.userId())
                    || !state.active() || !role.equals(state.role()) || version != state.securityVersion()) {
                throw new BadJwtException("Access token no longer authorized");
            }
        } catch (BadJwtException error) {
            throw error;
        } catch (Exception error) {
            // No fail-open fallback when Identity is unavailable; never log credentials or claims.
            throw new BadJwtException("Account authorization could not be verified");
        }
    }
}
