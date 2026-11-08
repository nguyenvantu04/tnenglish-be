package com.example.tnenglish.vocabularyservice.catalog.domain;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class LearnerTest {
    @AfterEach
    void clear() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void usesUserIdClaimInsteadOfSubject() {
        Jwt jwt = Jwt.withTokenValue("token")
                .header("alg", "none")
                .subject("ADMIN")
                .claim("userId", "af8fdfca-1111-4111-8111-111111111111")
                .build();
        SecurityContextHolder.getContext().setAuthentication(new JwtAuthenticationToken(
                jwt, List.of(new SimpleGrantedAuthority("ROLE_ADMIN"))));

        Learner learner = Learner.fromSecurityContext();

        assertThat(learner.userId()).isEqualTo("af8fdfca-1111-4111-8111-111111111111");
        assertThat(learner.admin()).isTrue();
    }

    @Test
    void fallsBackToAuthenticationNameWhenThereIsNoJwt() {
        SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken(
                "af8fdfca-1111-4111-8111-111111111111",
                null,
                List.of(new SimpleGrantedAuthority("ROLE_USER"))));

        assertThat(Learner.fromSecurityContext().userId())
                .isEqualTo("af8fdfca-1111-4111-8111-111111111111");
    }
}
