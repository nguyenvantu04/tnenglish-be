package com.example.tnenglish.vocabularyservice;

import com.example.tnenglish.vocabularyservice.catalog.InMemoryCatalogStore;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.MediaAsset;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordSetRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogStore;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessPlan;
import com.example.tnenglish.vocabularyservice.config.InternalServiceAuthenticationFilter;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import com.example.tnenglish.vocabularyservice.learning.InMemoryLearningPersistence;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(VocabularySecurityWebTest.VocabularyTestBeans.class)
class VocabularySecurityWebTest {
    private static final String SECRET =
            "test-secret-key-at-least-64-characters-long-for-hs512-vocabulary-tests";

    @Autowired
    MockMvc mockMvc;
    @Autowired
    InMemoryCatalogStore store;
    @Autowired
    MutableEntitlementClient entitlements;
    @Autowired
    FilterRegistrationBean<InternalServiceAuthenticationFilter> internalFilterRegistration;

    @BeforeEach
    void seed() {
        store.clear();
        entitlements.lookup.set(EntitlementLookup.NOT_PREMIUM);
        store.addCollection(new CollectionRecord(
                1, "Free", "free", null, null, "A1", "FREE", true, 1, "FLAT", 1,
                List.of(), 1, 1, Instant.EPOCH, Instant.EPOCH));
        store.addCollection(new CollectionRecord(
                2, "Hidden", "hidden", null, null, "A1", "FREE", false, 2, null, 1,
                List.of(), 0, 0, Instant.EPOCH, Instant.EPOCH));
        store.addWordSet(new WordSetRecord(
                10, "Unit", null, 1, "Free", true, "FREE", 1, null, null, null, null,
                1, Instant.EPOCH, Instant.EPOCH));
        store.addWord(new WordRecord(
                100, "apple", "qua tao", null, null, null, null, "NOUN", "A1", 10, "Unit",
                1, "Free", true, "FREE", null, null, null, null, null, null, null,
                null, null, 1, Instant.EPOCH, Instant.EPOCH));
        store.addMedia(new MediaAsset("clip1", "vocabulary/clip1", "audio/mpeg", 12));
        store.setProgress(3, 1);
    }

    @Test
    void anonymousCanReadMetadataButNotWordsOrAdminOrInternal() throws Exception {
        mockMvc.perform(get("/vocabulary/collections"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].slug").value("free"))
                .andExpect(jsonPath("$.data.items[?(@.slug=='hidden')]").doesNotExist());
        mockMvc.perform(get("/vocabulary/words").param("wordSetId", "10"))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        mockMvc.perform(get("/vocabulary/admin/collections"))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(get("/internal/vocabulary/stats/overview"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void userIsNotAdminAndUserJwtDoesNotOpenInternal() throws Exception {
        mockMvc.perform(get("/vocabulary/admin/collections").header(HttpHeaders.AUTHORIZATION, bearer("user-1", "USER")))
                .andExpect(status().isForbidden())
                .andExpect(header().string("X-Domain-Code", "FORBIDDEN"));
        mockMvc.perform(get("/internal/vocabulary/stats/overview")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1", "USER")))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(get("/vocabulary/words").param("wordSetId", "10")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1", "USER")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].word").value("apple"));
    }

    @Test
    void adminMethodSecuritySeesUnpublishedAndInternalTokenIsSeparate() throws Exception {
        mockMvc.perform(get("/vocabulary/admin/collections").header(HttpHeaders.AUTHORIZATION, bearer("admin-1", "ADMIN")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[?(@.slug=='hidden')]").exists());
        mockMvc.perform(get("/internal/vocabulary/stats/overview").header("X-Internal-Token", "test-internal-token"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.availability").value("LIVE"))
                .andExpect(jsonPath("$.data.progressLearnedTotal").value(3))
                .andExpect(jsonPath("$.data.collectionsTotal").value(2));
        mockMvc.perform(get("/internal/vocabulary/stats/overview").header("X-Internal-Token", "wrong"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void compatibilityAliasAndMediaPolicy() throws Exception {
        mockMvc.perform(get("/vocabulary-sets/slug/free"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.name").value("Free"));
        mockMvc.perform(get("/vocabulary/media/{assetId}", "bad:id")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1", "USER")))
                .andExpect(status().isBadRequest())
                .andExpect(header().string("X-Domain-Code", "MEDIA_PATH_REJECTED"));
        mockMvc.perform(get("/vocabulary/media/clip1")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1", "USER")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.contentType").value("audio/mpeg"));
    }

    @Test
    void internalFilterIsNotRegisteredAsASecondServletFilter() {
        assertThat(internalFilterRegistration.isEnabled()).isFalse();
    }

    @Test
    void malformedRateDoesNotBecomeServerError() throws Exception {
        mockMvc.perform(post("/vocabulary/me/sessions/647bf80c-827e-481a-8cd8-ebf9b092c7c2/actions")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1", "USER"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientEventId":"647bf80c-827e-481a-8cd8-ebf9b092c7c2","occurrenceId":"ad20f212-3e5f-40a2-98af-06ecf78571f5","expectedSessionRevision":0,"action":"RATE"}
                                """))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
    }

    @Test
    void sessionWriteIsDisabledByDefault() throws Exception {
        mockMvc.perform(post("/vocabulary/me/sessions")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1", "USER"))
                        .header("Idempotency-Key", "647bf80c-827e-481a-8cd8-ebf9b092c7c2")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"source":"WORD_SET","sourceId":10,"intent":"SRS","mode":"FLASHCARD","limit":20}
                                """))
                .andExpect(status().isServiceUnavailable())
                .andExpect(header().string("X-Domain-Code", "WRITES_DISABLED"));
    }

    @Test
    void statsFailureDoesNotReturnZeroDashboard() throws Exception {
        store.setFailOverview(true);
        mockMvc.perform(get("/internal/vocabulary/stats/overview").header("X-Internal-Token", "test-internal-token"))
                .andExpect(status().isServiceUnavailable())
                .andExpect(header().string("X-Domain-Code", "DEPENDENCY_UNAVAILABLE"))
                .andExpect(jsonPath("$.data").doesNotExist());
    }

    private static String bearer(String subject, String role) throws Exception {
        SignedJWT jwt = new SignedJWT(
                new JWSHeader(JWSAlgorithm.HS512),
                new JWTClaimsSet.Builder()
                        .subject(subject)
                        .claim("role", role)
                        .expirationTime(new Date(System.currentTimeMillis() + 60_000))
                        .build());
        jwt.sign(new MACSigner(SECRET));
        return "Bearer " + jwt.serialize();
    }

    @TestConfiguration
    static class VocabularyTestBeans {
        @Bean
        @Primary
        InMemoryCatalogStore inMemoryCatalogStore() {
            return new InMemoryCatalogStore();
        }

        @Bean
        @Primary
        MutableEntitlementClient mutableEntitlementClient() {
            return new MutableEntitlementClient();
        }

        @Bean
        LearningPersistence learningPersistence() {
            return new InMemoryLearningPersistence();
        }

        @Bean
        com.example.tnenglish.vocabularyservice.learning.application.ProgressQueryStore progressQueryStore() {
            return new com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa.InMemoryProgressQueryStore();
        }

        @Bean
        com.example.tnenglish.vocabularyservice.wordlist.InMemorySavedWordStore savedWordStore() {
            return new com.example.tnenglish.vocabularyservice.wordlist.InMemorySavedWordStore();
        }

        @Bean
        EligibleWordSource eligibleWordSource() {
            return new EligibleWordSource() {
                @Override
                public java.util.List<EligibleWord> load(String source, Long sourceId, boolean excludePremium, int limit) {
                    return java.util.List.of();
                }

                @Override
                public java.util.List<EligibleWord> due(
                        String userId, java.time.Instant cutoff, boolean excludePremium, int limit) {
                    return java.util.List.of();
                }

                @Override
                public WordAccess access(long vocabularyId) {
                    return WordAccess.open();
                }

                @Override
                public ParentAccess parent(Long sourceId) {
                    return new ParentAccess(true, true, AccessPlan.FREE);
                }
            };
        }
    }

    static final class MutableEntitlementClient implements AuthEntitlementClient {
        final AtomicReference<EntitlementLookup> lookup = new AtomicReference<>(EntitlementLookup.NOT_PREMIUM);

        @Override
        public EntitlementLookup lookup(String userId) {
            return lookup.get();
        }
    }
}
