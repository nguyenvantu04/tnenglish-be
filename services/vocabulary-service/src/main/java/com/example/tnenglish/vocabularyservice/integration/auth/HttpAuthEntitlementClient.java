package com.example.tnenglish.vocabularyservice.integration.auth;

import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;

/**
 * Gọi auth-service trực tiếp, không qua gateway. Timeout/5xx là 503 ở tầng catalog,
 * không copy nhánh return null rồi coi như mất premium.
 */
@Component
@Profile("!test")
public class HttpAuthEntitlementClient implements AuthEntitlementClient {
    private final RestClient restClient;
    private final AuthSummaryInterpreter interpreter;
    private final TtlEntitlementCache cache;
    private final ObjectMapper objectMapper;
    private final String internalToken;

    public HttpAuthEntitlementClient(
            @Value("${app.vocabulary.auth-service.base-url}") String baseUrl,
            @Value("${app.vocabulary.auth-service.internal-token:}") String internalToken,
            @Value("${app.vocabulary.auth-service.connect-timeout-ms:1000}") int connectTimeoutMs,
            @Value("${app.vocabulary.auth-service.read-timeout-ms:2000}") int readTimeoutMs,
            @Value("${app.vocabulary.auth-service.cache-ttl-seconds:30}") int cacheTtlSeconds,
            ObjectMapper objectMapper) {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofMillis(connectTimeoutMs));
        factory.setReadTimeout(Duration.ofMillis(readTimeoutMs));
        this.restClient = RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
        this.interpreter = new AuthSummaryInterpreter();
        this.cache = new TtlEntitlementCache(Clock.systemUTC(), Duration.ofSeconds(cacheTtlSeconds));
        this.objectMapper = objectMapper;
        this.internalToken = internalToken == null ? "" : internalToken;
    }

    @Override
    public EntitlementLookup lookup(String userId) {
        if (userId == null || userId.isBlank()) {
            return EntitlementLookup.UNAVAILABLE;
        }
        return cache.get(userId).orElseGet(() -> fetch(userId));
    }

    private EntitlementLookup fetch(String userId) {
        EntitlementLookup lookup;
        try {
            lookup = restClient.get()
                    .uri("/internal/users/{id}/summary", userId)
                    .header("X-Internal-Token", internalToken)
                    .exchange((request, response) -> {
                        int status = response.getStatusCode().value();
                        String raw = new String(response.getBody().readAllBytes(), StandardCharsets.UTF_8);
                        JsonNode body = raw.isBlank() ? null : objectMapper.readTree(raw);
                        return interpreter.interpret(status, body, false);
                    });
        } catch (RestClientException ex) {
            lookup = EntitlementLookup.UNAVAILABLE;
        } catch (Exception ex) {
            lookup = EntitlementLookup.UNAVAILABLE;
        }
        cache.put(userId, lookup);
        return lookup;
    }
}
