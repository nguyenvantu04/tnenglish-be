package com.example.tnenglish.vocabularyservice.catalog.domain;

import org.springframework.security.authentication.AnonymousAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

public record Learner(boolean authenticated, String userId, boolean admin) {
    public static Learner anonymous() {
        return new Learner(false, null, false);
    }

    public static Learner fromSecurityContext() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !auth.isAuthenticated() || auth instanceof AnonymousAuthenticationToken) {
            return anonymous();
        }
        boolean admin = auth.getAuthorities().stream()
                .anyMatch(granted -> "ROLE_ADMIN".equals(granted.getAuthority()));
        return new Learner(true, auth.getName(), admin);
    }
}
