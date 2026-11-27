package com.example.tnenglish.speakingservice.security;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

@Component
public class SpeakingUser {
    public String id() {
        Jwt jwt = jwt();
        String userId = jwt.getClaimAsString("userId");
        if (userId == null || userId.isBlank()) {
            throw new AppException(SpeakingErrorCode.UNAUTHENTICATED);
        }
        return userId;
    }

    public boolean admin() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        return hasAnyAuthority(authentication, Set.of("ROLE_ADMIN"));
    }

    public boolean hasPermission(SpeakingPermission permission) {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null) return false;
        Set<String> authorities = authentication.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority)
                .collect(Collectors.toSet());
        List<String> claimPermissions = authentication.getPrincipal() instanceof Jwt jwt
                ? jwt.getClaimAsStringList("permissions")
                : null;
        // If a token carries an explicit permissions list, honor that narrower scope even on admin tokens.
        if (claimPermissions != null) {
            return claimPermissions.contains(permission.code());
        }
        if (authorities.contains(permission.code()) || authorities.contains(permission.roleAuthority())) {
            return true;
        }
        // OPS_MANAGE implies OPS_READ for dedicated ops managers.
        if (permission == SpeakingPermission.OPS_READ
                && (authorities.contains(SpeakingPermission.OPS_MANAGE.code())
                || authorities.contains(SpeakingPermission.OPS_MANAGE.roleAuthority()))) {
            return true;
        }
        // Consolidated ROLE_ADMIN maps to all four permissions until separate sub-roles are issued.
        return authorities.contains("ROLE_ADMIN");
    }

    public void requirePermission(SpeakingPermission permission) {
        if (!hasPermission(permission)) throw new AppException(SpeakingErrorCode.FORBIDDEN);
    }

    public void requireAdmin() {
        if (!admin()) throw new AppException(SpeakingErrorCode.FORBIDDEN);
    }

    public List<String> grantedPermissions() {
        return Arrays.stream(SpeakingPermission.values())
                .filter(this::hasPermission)
                .map(SpeakingPermission::code)
                .toList();
    }

    private static boolean hasAnyAuthority(Authentication authentication, Set<String> expected) {
        if (authentication == null) return false;
        return authentication.getAuthorities().stream().map(GrantedAuthority::getAuthority).anyMatch(expected::contains);
    }

    private Jwt jwt() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !(authentication.getPrincipal() instanceof Jwt jwt)) {
            throw new AppException(SpeakingErrorCode.UNAUTHENTICATED);
        }
        return jwt;
    }
}
