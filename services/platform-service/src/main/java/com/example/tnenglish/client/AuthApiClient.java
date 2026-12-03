package com.example.tnenglish.client;

import com.example.tnenglish.dto.response.InternalUserStatsView;
import com.example.tnenglish.dto.response.InternalUserSummaryView;
import com.example.tnenglish.enums.PremiumPackage;
import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestTemplate;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Client gọi internal API của auth-service (đi thẳng :8083, không qua gateway,
 * kèm header X-Internal-Token). Summary cache 30s trong memory để các gate
 * (premium/deactivated) không phải gọi mạng mỗi request.
 */
@Component
@Slf4j
public class AuthApiClient {

    private static final ObjectMapper MAPPER = new ObjectMapper()
            // Cần JavaTimeModule để (de)serialize java.time.Instant (premiumExpiresAt...) của auth-service.
            .registerModule(new JavaTimeModule())
            .configure(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES, false);
    private static final long CACHE_TTL_SECONDS = 30;

    private final RestTemplate restTemplate;
    private final String baseUrl;
    private final String internalToken;
    private final Map<String, CachedSummary> summaryCache = new ConcurrentHashMap<>();

    public AuthApiClient(
            @Value("${app.auth-service.base-url:http://localhost:8083}") String baseUrl,
            @Value("${app.auth-service.internal-token:dev-internal-token-change-me}") String internalToken) {
        this.baseUrl = baseUrl;
        this.internalToken = internalToken;
        this.restTemplate = new RestTemplate();
    }

    public InternalUserSummaryView getSummary(String userId) {
        CachedSummary cached = summaryCache.get(userId);
        if (cached != null && cached.fetchedAt().isAfter(Instant.now().minusSeconds(CACHE_TTL_SECONDS))) {
            return cached.summary();
        }
        InternalUserSummaryView summary = exchange(
                "/internal/users/" + userId + "/summary", HttpMethod.GET, null,
                InternalUserSummaryView.class);
        if (summary != null) {
            summaryCache.put(userId, new CachedSummary(Instant.now(), summary));
        }
        return summary;
    }

    /** Allowance decisions must not use cached role/plan state or unbounded identity transport. */
    public InternalUserSummaryView getAllowanceSummary(String userId) {
        var factory = new org.springframework.http.client.SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(500); factory.setReadTimeout(1500);
        var client = new RestTemplate(factory);
        HttpHeaders headers = new HttpHeaders(); headers.set("X-Internal-Token", internalToken);
        try {
            String raw = client.exchange(baseUrl + "/internal/users/" + userId + "/summary", HttpMethod.GET,
                    new HttpEntity<>(headers), String.class).getBody();
            JsonNode data = MAPPER.readTree(raw == null ? "{}" : raw).path("data");
            if (!data.isObject() || !data.path("id").asText().equals(userId)
                    || !data.path("deactivated").isBoolean() || !data.path("premiumActive").isBoolean())
                throw new IllegalStateException("Invalid allowance identity");
            return MAPPER.treeToValue(data, InternalUserSummaryView.class);
        } catch (RestClientException | com.fasterxml.jackson.core.JsonProcessingException | IllegalStateException ex) {
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "AI_ALLOWANCE_UNAVAILABLE");
        }
    }

    public List<InternalUserSummaryView> getBatch(List<String> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return List.of();
        }
        InternalUserSummaryView[] result = exchange(
                "/internal/users/batch", HttpMethod.POST, Map.of("ids", userIds),
                InternalUserSummaryView[].class);
        return result == null ? List.of() : List.of(result);
    }

    public InternalUserSummaryView grantPremium(String userId, PremiumPackage packageType) {
        // No safe deduplication key can be invented here: callers must supply the durable order ID.
        throw new org.springframework.web.server.ResponseStatusException(
                org.springframework.http.HttpStatus.BAD_REQUEST, "PREMIUM_GRANT_KEY_REQUIRED");
    }

    /** Cross-service order idempotency; uncertain transport must keep the Platform payment retryable. */
    public InternalUserSummaryView grantPremium(String userId, PremiumPackage packageType, String grantKey) {
        var factory = new org.springframework.http.client.SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(1000); factory.setReadTimeout(5000);
        var headers = new HttpHeaders(); headers.set("X-Internal-Token", internalToken); headers.setContentType(MediaType.APPLICATION_JSON);
        InternalUserSummaryView result;
        try {
            String raw = new RestTemplate(factory).exchange(baseUrl + "/internal/users/" + userId + "/premium/grant", HttpMethod.POST,
                    new HttpEntity<>(Map.of("packageType", packageType.name(), "grantKey", grantKey), headers), String.class).getBody();
            result = MAPPER.treeToValue(MAPPER.readTree(raw == null ? "{}" : raw).path("data"), InternalUserSummaryView.class);
        } catch (RestClientException | com.fasterxml.jackson.core.JsonProcessingException ex) {
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "PREMIUM_GRANT_UNCONFIRMED");
        }
        summaryCache.remove(userId);
        if (result == null || !userId.equals(result.id()))
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "PREMIUM_GRANT_UNCONFIRMED");
        return result;
    }

    public void deactivateUser(String userId) {
        exchange("/internal/users/" + userId + "/deactivate", HttpMethod.POST, null, Void.class);
        summaryCache.remove(userId);
    }

    public InternalUserStatsView getStats() {
        // Dashboard must fail visibly and finish within a bounded upstream wait.
        // Keep the other identity/payment operations' transport behavior unchanged.
        var factory = new org.springframework.http.client.SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(1000);
        factory.setReadTimeout(3000);
        var client = new RestTemplate(factory);
        HttpHeaders headers = new HttpHeaders();
        headers.set("X-Internal-Token", internalToken);
        try {
            String raw = client.exchange(baseUrl + "/internal/users/stats", HttpMethod.GET,
                    new HttpEntity<>(headers), String.class).getBody();
            JsonNode data = MAPPER.readTree(raw == null ? "{}" : raw).path("data");
            if (!data.isObject()) throw new IllegalStateException("Missing statistics");
            for (String key : List.of("totalUsers", "activeUsers", "newUsersToday", "newUsersThisWeek",
                    "newUsersThisMonth", "activePremiumUsers", "expiredPremiumUsers")) {
                JsonNode count = data.path(key);
                if (!count.isIntegralNumber() || !count.canConvertToLong() || count.longValue() < 0)
                    throw new IllegalStateException("Invalid statistics");
            }
            return MAPPER.treeToValue(data, InternalUserStatsView.class);
        } catch (RestClientException | com.fasterxml.jackson.core.JsonProcessingException | IllegalStateException e) {
            log.warn("Dashboard identity statistics unavailable ({})", e.getClass().getSimpleName());
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "Account statistics unavailable");
        }
    }

    private <T> T exchange(String path, HttpMethod method, Object body, Class<T> type) {
        try {
            HttpHeaders headers = new HttpHeaders();
            headers.set("X-Internal-Token", internalToken);
            headers.setContentType(MediaType.APPLICATION_JSON);
            String raw = restTemplate.exchange(
                    baseUrl + path, method, new HttpEntity<>(body, headers), String.class).getBody();
            if (type == Void.class) {
                return null;
            }
            JsonNode data = MAPPER.readTree(raw == null ? "{}" : raw).path("data");
            return MAPPER.treeToValue(data, type);
        } catch (RestClientException | com.fasterxml.jackson.core.JsonProcessingException e) {
            log.error("Gọi auth-service {} {} thất bại: {}", method, path, e.getMessage());
            return null;
        }
    }

    private record CachedSummary(Instant fetchedAt, InternalUserSummaryView summary) {
    }
}
