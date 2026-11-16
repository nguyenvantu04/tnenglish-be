package com.example.tnenglish.vocabularyservice.catalog;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.api.VocabularyAdminContentController;
import com.example.tnenglish.vocabularyservice.catalog.application.AdminContentService;
import com.example.tnenglish.vocabularyservice.catalog.application.AdminContentDraft;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.core.authority.AuthorityUtils;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

/** Actual Spring method-security proxy; not a full JWT/network integration test. */
class AdminContentSecurityTest {
    @Configuration
    @EnableMethodSecurity
    static class Config {
        @Bean VocabularyAdminContentController controller(AdminContentService content) {
            return new VocabularyAdminContentController(content);
        }
    }

    @AfterEach void clear() { SecurityContextHolder.clearContext(); }

    @Test void ordinaryUserCannotReadOrPublishThroughMethodProxy() {
        try (var context = securityContext()) {
            authenticate("ROLE_USER");
            var controller = context.getBean(VocabularyAdminContentController.class);
            assertThatThrownBy(() -> controller.word(1)).isInstanceOf(AccessDeniedException.class);
            assertThatThrownBy(() -> controller.words(1, null, 0, 20)).isInstanceOf(AccessDeniedException.class);
            assertThatThrownBy(() -> controller.publish(1,
                    new VocabularyAdminContentController.PublicationRequest(1, true), jwt(true)))
                    .isInstanceOf(AccessDeniedException.class);
            verifyNoInteractions(context.getBean(AdminContentService.class));
        }
    }

    @Test void adminMustSupplyUserIdClaimNotSubjectFallbackForWrites() {
        try (var context = securityContext()) {
            authenticate("ROLE_ADMIN");
            var controller = context.getBean(VocabularyAdminContentController.class);
            assertThatThrownBy(() -> controller.publish(1,
                    new VocabularyAdminContentController.PublicationRequest(1, true), jwt(false)))
                    .isInstanceOf(AppException.class);
            verifyNoInteractions(context.getBean(AdminContentService.class));
            controller.publish(1, new VocabularyAdminContentController.PublicationRequest(1, true), jwt(true));
            verify(context.getBean(AdminContentService.class)).publish(1, 1, true, "admin-id");
        }
    }

    @Test void wordWritesEnforceRoleAndUserIdBeforeCallingService() {
        try (var context = securityContext()) {
            var controller = context.getBean(VocabularyAdminContentController.class);
            AdminContentDraft draft = new AdminContentDraft(1, "apple", "fruit", null, null,
                    null, null, null, null, null, null, null, null, null, null, null);
            authenticate("ROLE_USER");
            assertThatThrownBy(() -> controller.updateWord(7, draft, jwt(true)))
                    .isInstanceOf(AccessDeniedException.class);
            authenticate("ROLE_ADMIN");
            assertThatThrownBy(() -> controller.updateWord(7, draft, jwt(false)))
                    .isInstanceOf(AppException.class);
            verifyNoInteractions(context.getBean(AdminContentService.class));
            controller.updateWord(7, draft, jwt(true));
            verify(context.getBean(AdminContentService.class)).updateWord(7, draft, "admin-id");
        }
    }

    private static AnnotationConfigApplicationContext securityContext() {
        var context = new AnnotationConfigApplicationContext();
        // The service is a double, not a persistence bean. Pre-register it so Spring does not
        // inject @PersistenceContext into the Mockito class. The controller still uses the
        // actual @EnableMethodSecurity proxy; production JPA is tested separately.
        context.getBeanFactory().registerSingleton("content", mock(AdminContentService.class));
        context.register(Config.class);
        context.refresh();
        return context;
    }

    private static void authenticate(String role) {
        SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken(
                "login-name", "", AuthorityUtils.createAuthorityList(role)));
    }

    private static Jwt jwt(boolean userId) {
        var builder = Jwt.withTokenValue("test").header("alg", "none").subject("login-name");
        if (userId) builder.claim("userId", "admin-id");
        return builder.build();
    }
}
