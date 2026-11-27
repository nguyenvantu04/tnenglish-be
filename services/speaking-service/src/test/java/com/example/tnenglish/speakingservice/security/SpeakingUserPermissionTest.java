package com.example.tnenglish.speakingservice.security;

import com.example.tnenglish.common.exception.AppException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class SpeakingUserPermissionTest {
    private final SpeakingUser users = new SpeakingUser();

    @AfterEach
    void clear() { SecurityContextHolder.clearContext(); }

    private void authenticate(Map<String, Object> claims, String... authorities) {
        Jwt jwt = new Jwt("token", Instant.now(), Instant.now().plusSeconds(60), Map.of("alg", "HS512"), claims);
        var granted = java.util.Arrays.stream(authorities).map(SimpleGrantedAuthority::new).toList();
        SecurityContextHolder.getContext().setAuthentication(new JwtAuthenticationToken(jwt, granted));
    }

    @Test
    void consolidatedAdminRoleHasAllFourSpeakingPermissions() {
        authenticate(Map.of("userId", "admin-1"), "ROLE_ADMIN");
        assertEquals(4, users.grantedPermissions().size());
        for (SpeakingPermission permission : SpeakingPermission.values()) {
            assertDoesNotThrow(() -> users.requirePermission(permission));
        }
    }

    @Test
    void granularEditorRoleCannotPublishOrReadOperations() {
        authenticate(Map.of("userId", "editor-1"), "ROLE_SPEAKING_EDITOR");
        assertDoesNotThrow(() -> users.requirePermission(SpeakingPermission.CONTENT_WRITE));
        assertThrows(AppException.class, () -> users.requirePermission(SpeakingPermission.PUBLISH));
        assertThrows(AppException.class, () -> users.requirePermission(SpeakingPermission.OPS_READ));
    }

    @Test
    void explicitPermissionsClaimNarrowsAccessEvenWhenRoleAdminPresent() {
        authenticate(Map.of("userId", "ops-1", "permissions", List.of("speaking.ops.read")), "ROLE_ADMIN");
        assertDoesNotThrow(() -> users.requirePermission(SpeakingPermission.OPS_READ));
        assertThrows(AppException.class, () -> users.requirePermission(SpeakingPermission.CONTENT_WRITE));
        assertThrows(AppException.class, () -> users.requirePermission(SpeakingPermission.PUBLISH));
    }
}
