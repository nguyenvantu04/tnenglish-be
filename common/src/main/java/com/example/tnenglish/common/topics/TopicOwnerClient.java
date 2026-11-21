package com.example.tnenglish.common.topics;

import org.springframework.http.HttpStatus;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.web.server.ResponseStatusException;
import java.time.Duration;
import java.util.List;

/** Explicitly constructed per consumer. Never calls the public gateway. */
public class TopicOwnerClient {
    private final RestClient client;
    private final String token;
    public TopicOwnerClient(String baseUrl, String token) {
        this.token = token == null ? "" : token;
        var factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(2));
        factory.setReadTimeout(Duration.ofSeconds(3));
        client = RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
    }
    public TopicSnapshot snapshot() {
        configured();
        try {
            TopicSnapshot result = client.get().uri("/internal/topics/snapshot")
                    .header("X-Internal-Token", token).retrieve().body(TopicSnapshot.class);
            if (result == null) throw new IllegalArgumentException("Empty topic snapshot");
            result.validate();
            return result;
        } catch (RuntimeException ex) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Topic owner unavailable; retry", ex);
        }
    }
    public void validate(List<Long> ids) {
        if (ids.isEmpty()) return;
        configured();
        try {
            client.post().uri("/internal/topics/validate").header("X-Internal-Token", token)
                    .body(ids).retrieve().toBodilessEntity();
        } catch (RestClientResponseException ex) {
            if (ex.getStatusCode().value() == 409 || ex.getStatusCode().value() == 400)
                throw new ResponseStatusException(HttpStatus.CONFLICT, "Topic missing or retired; reload", ex);
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Topic validation unavailable; retry", ex);
        } catch (RuntimeException ex) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Topic validation unavailable; retry", ex);
        }
    }
    private void configured() {
        if (token.isBlank()) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Topic integration not configured");
    }
}
