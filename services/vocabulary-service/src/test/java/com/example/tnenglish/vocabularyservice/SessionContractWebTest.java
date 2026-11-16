package com.example.tnenglish.vocabularyservice;

import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.CommitBatch;
import com.example.tnenglish.vocabularyservice.learning.application.LearningPersistence.StoredReceipt;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionItem;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.SessionState;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.UUID;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(VocabularySecurityWebTest.VocabularyTestBeans.class)
class SessionContractWebTest {
    private static final String SECRET =
            "test-secret-key-at-least-64-characters-long-for-hs512-vocabulary-tests";

    @Autowired
    MockMvc mockMvc;
    @Autowired
    LearningPersistence persistence;
    @Autowired
    VocabularySecurityWebTest.MutableEntitlementClient entitlements;

    @Test
    void omittedNegativeRevisionAndMalformedUuidAreDomain422() throws Exception {
        String token = bearer("user-1");
        UUID sessionId = UUID.randomUUID();
        mockMvc.perform(post("/vocabulary/me/sessions/" + sessionId + "/actions")
                        .header(HttpHeaders.AUTHORIZATION, token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"clientEventId\":\"" + UUID.randomUUID() + "\",\"occurrenceId\":\"" + UUID.randomUUID()
                                + "\",\"action\":\"REVEAL\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        mockMvc.perform(post("/vocabulary/me/sessions/" + sessionId + "/actions")
                        .header(HttpHeaders.AUTHORIZATION, token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"clientEventId\":\"" + UUID.randomUUID() + "\",\"occurrenceId\":\"" + UUID.randomUUID()
                                + "\",\"action\":\"REVEAL\",\"expectedSessionRevision\":-1}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        mockMvc.perform(post("/vocabulary/me/sessions/" + sessionId + "/actions")
                        .header(HttpHeaders.AUTHORIZATION, token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"clientEventId\":\"" + UUID.randomUUID() + "\",\"occurrenceId\":\"" + UUID.randomUUID()
                                + "\",\"action\":\"RATE\",\"expectedSessionRevision\":0,\"expectedProgressRevision\":0,\"rating\":\"NOPE\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        mockMvc.perform(get("/vocabulary/me/sessions/not-a-uuid").header(HttpHeaders.AUTHORIZATION, token))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
    }

    @Test
    void invalidModeIsRejectedBeforeUnavailableEntitlement() throws Exception {
        entitlements.lookup.set(EntitlementLookup.UNAVAILABLE);
        mockMvc.perform(post("/vocabulary/me/sessions")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"source\":\"WORD_SET\",\"sourceId\":10,\"intent\":\"SRS\",\"mode\":\"GHOST_MODE\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "MODE_NOT_AVAILABLE"));
        mockMvc.perform(post("/vocabulary/me/sessions")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"source\":\"DAILY_DUE\",\"sourceId\":10,\"intent\":\"SRS\",\"mode\":\"FLASHCARD\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        mockMvc.perform(post("/vocabulary/me/sessions")
                        .header(HttpHeaders.AUTHORIZATION, bearer("user-1"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"source\":\"WORD_SET\",\"sourceId\":0,\"intent\":\"SRS\",\"mode\":\"FLASHCARD\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
    }

    @Test
    void expiredGetReturnsStatusWithoutActivePrompt() throws Exception {
        UUID sessionId = UUID.randomUUID();
        UUID occurrence = UUID.randomUUID();
        persistence.commit(new CommitBatch(
                new SessionState(sessionId, "user-1", "WORD_SET", 9L, "SRS", "FLASHCARD", "ACTIVE", 0, 1L,
                        Instant.EPOCH, "0/1;reinforcement=0", 0),
                List.of(new SessionItem(occurrence, sessionId, 5L, 0, "QUESTION", 1, 0,
                        "secret-word", "meaning", null, null, null, null, false, true,
                        2.5, 0, 0, "NEW", null, null, "FLASHCARD", null, null, null)),
                null, null, false, new StoredReceipt(UUID.randomUUID(), "hash", "{}"), Instant.EPOCH));
        mockMvc.perform(get("/vocabulary/me/sessions/" + sessionId).header(HttpHeaders.AUTHORIZATION, bearer("user-1")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("EXPIRED"))
                .andExpect(jsonPath("$.data.prompt").value(nullValue()))
                .andExpect(jsonPath("$.data.summary").value("0/1;reinforcement=0"))
                .andExpect(content().string(not(containsString("secret-word"))));
    }

    private static String bearer(String subject) throws Exception {
        SignedJWT jwt = new SignedJWT(
                new JWSHeader(JWSAlgorithm.HS512),
                new JWTClaimsSet.Builder()
                        .subject("login-" + subject)
                        .claim("userId", subject)
                        .claim("role", "USER")
                        .expirationTime(new Date(System.currentTimeMillis() + 60_000))
                        .build());
        jwt.sign(new MACSigner(SECRET));
        return "Bearer " + jwt.serialize();
    }
}
