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
        InternalUserSummaryView result = exchange(
                "/internal/users/" + userId + "/premium/grant", HttpMethod.POST,
                Map.of("packageType", packageType.name()), InternalUserSummaryView.class);
        summaryCache.remove(userId);
        return result;
    }

    public void deactivateUser(String userId) {
        exchange("/internal/users/" + userId + "/deactivate", HttpMethod.POST, null, Void.class);
        summaryCache.remove(userId);
    }

    public InternalUserStatsView getStats() {
        return exchange("/internal/users/stats", HttpMethod.GET, null, InternalUserStatsView.class);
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
