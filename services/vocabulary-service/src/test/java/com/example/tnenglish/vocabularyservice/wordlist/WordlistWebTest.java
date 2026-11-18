package com.example.tnenglish.vocabularyservice.wordlist;

import com.example.tnenglish.vocabularyservice.VocabularySecurityWebTestBeans;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Date;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = "app.vocabulary.writes-enabled=true")
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(VocabularySecurityWebTestBeans.class)
class WordlistWebTest {
    private static final String SECRET =
            "test-secret-key-at-least-64-characters-long-for-hs512-vocabulary-tests";

    @Autowired
    MockMvc mockMvc;
    @Autowired
    InMemorySavedWordStore store;

    @BeforeEach
    void reset() {
        store.clear();
    }

    @Test
    void anonymousIsRejected() throws Exception {
        mockMvc.perform(get("/vocabulary/me/wordlist"))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(post("/vocabulary/me/wordlist")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"word\":\"hello\"}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void saveListUpdateDeleteRoundTrip() throws Exception {
        String alice = bearer("alice");
        mockMvc.perform(post("/vocabulary/me/wordlist")
                        .header(HttpHeaders.AUTHORIZATION, alice)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"word\":\"Hello,\",\"contextSentence\":\"Hello, world\",\"source\":\"DICTATION\",\"sourceRef\":\"lesson-7\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.data.created").value(true))
                .andExpect(jsonPath("$.data.word.word").value("Hello"))
                .andExpect(content().string(not(containsString("alice"))));

        mockMvc.perform(post("/vocabulary/me/wordlist")
                        .header(HttpHeaders.AUTHORIZATION, alice)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"word\":\"hello\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.created").value(false));

        long id = store.findByNormalized("alice", "hello").orElseThrow().id();

        mockMvc.perform(patch("/vocabulary/me/wordlist/" + id)
                        .header(HttpHeaders.AUTHORIZATION, alice)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"meaning\":\"xin chào\",\"note\":\"chào hỏi\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.meaning").value("xin chào"));

        mockMvc.perform(get("/vocabulary/me/wordlist").param("keyword", "chào")
                        .header(HttpHeaders.AUTHORIZATION, alice))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.totalElements").value(1))
                .andExpect(jsonPath("$.data.items[0].source").value("DICTATION"));

        mockMvc.perform(get("/vocabulary/me/wordlist/stats").header(HttpHeaders.AUTHORIZATION, alice))
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.learning").value(1));

        mockMvc.perform(get("/vocabulary/me/wordlist/lookup").param("word", "HELLO")
                        .header(HttpHeaders.AUTHORIZATION, alice))
                .andExpect(jsonPath("$.data.saved").value(true));

        mockMvc.perform(post("/vocabulary/me/wordlist/" + id + "/review")
                        .header(HttpHeaders.AUTHORIZATION, alice)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"correct\":true}"))
                .andExpect(jsonPath("$.data.reviewCount").value(1));

        // Bob không xoá được từ của Alice.
        mockMvc.perform(delete("/vocabulary/me/wordlist/" + id).header(HttpHeaders.AUTHORIZATION, bearer("bob")))
                .andExpect(status().isNotFound());

        mockMvc.perform(delete("/vocabulary/me/wordlist/" + id).header(HttpHeaders.AUTHORIZATION, alice))
                .andExpect(status().isOk());
        mockMvc.perform(get("/vocabulary/me/wordlist").header(HttpHeaders.AUTHORIZATION, alice))
                .andExpect(jsonPath("$.data.totalElements").value(0));
    }

    @Test
    void invalidPayloadsAreDomain422() throws Exception {
        String alice = bearer("alice");
        mockMvc.perform(post("/vocabulary/me/wordlist")
                        .header(HttpHeaders.AUTHORIZATION, alice)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"word\":\"\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        mockMvc.perform(post("/vocabulary/me/wordlist")
                        .header(HttpHeaders.AUTHORIZATION, alice)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"word\":\"ok\",\"source\":\"EVIL\"}"))
                .andExpect(status().isUnprocessableEntity());
        mockMvc.perform(get("/vocabulary/me/wordlist").param("size", "500")
                        .header(HttpHeaders.AUTHORIZATION, alice))
                .andExpect(status().isUnprocessableEntity());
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
