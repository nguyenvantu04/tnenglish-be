package com.example.tnenglish.speakingservice.integration;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

/** Fail closed. Admin vẫn bị kiểm tra, không được hạn mức vô hạn. */
@Component
public class EntitlementClient {
    private final SpeakingProperties properties;
    private final ObjectMapper mapper;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();

    public EntitlementClient(SpeakingProperties properties, ObjectMapper mapper) {
        this.properties = properties;
        this.mapper = mapper;
    }

    public Account requireActive(String userId) {
        if (properties.internalToken() == null || properties.internalToken().isBlank()) {
            throw new AppException(SpeakingErrorCode.AUTH_UNAVAILABLE);
        }
        try {
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(properties.authBaseUrl() + "/internal/users/" + userId + "/summary"))
                    .timeout(Duration.ofSeconds(4))
                    .header("X-Internal-Token", properties.internalToken())
                    .GET().build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) throw new AppException(SpeakingErrorCode.AUTH_UNAVAILABLE);
            JsonNode data = mapper.readTree(response.body()).path("data");
            if (!userId.equals(data.path("id").asText()) || data.path("deactivated").asBoolean(true)) {
                throw new AppException(SpeakingErrorCode.FORBIDDEN);
            }
            return new Account(data.path("premiumActive").asBoolean(false), "ADMIN".equals(data.path("role").asText()));
        } catch (AppException ex) {
            throw ex;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AppException(SpeakingErrorCode.AUTH_UNAVAILABLE);
        } catch (Exception ex) {
            throw new AppException(SpeakingErrorCode.AUTH_UNAVAILABLE);
        }
    }

    public record Account(boolean premium, boolean admin) {}
}
