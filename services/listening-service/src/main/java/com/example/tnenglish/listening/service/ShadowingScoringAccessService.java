package com.example.tnenglish.listening.service;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.listening.exception.ShadowingErrorCode;
import com.example.tnenglish.listening.util.ShadowingCurrentUserIdProvider;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

/** Quyền Azure lấy từ auth-service, không tin plan/role do frontend gửi lên. */
@Service
public class ShadowingScoringAccessService {
    private final ShadowingCurrentUserIdProvider currentUser;
    private final AzurePronunciationAssessor azure;
    private final GroqWhisperClient whisper;
    private final String authBaseUrl;
    private final String internalToken;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final ObjectMapper mapper = new ObjectMapper();

    public ShadowingScoringAccessService(ShadowingCurrentUserIdProvider currentUser,
            AzurePronunciationAssessor azure, GroqWhisperClient whisper,
            @Value("${app.auth-service.base-url:http://localhost:8083}") String authBaseUrl,
            @Value("${app.auth-service.internal-token:dev-internal-token-change-me}") String internalToken) {
        this.currentUser = currentUser;
        this.azure = azure;
        this.whisper = whisper;
        this.authBaseUrl = authBaseUrl;
        this.internalToken = internalToken;
    }

    public ScoringOptions options() {
        return new ScoringOptions(hasPremium(), whisper.isConfigured(), azure.isConfigured());
    }

    public boolean hasPremium() {
        String userId = currentUser.getCurrentUserId();
        try {
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(authBaseUrl + "/internal/users/" + userId + "/summary"))
                    .timeout(Duration.ofSeconds(5))
                    .header("X-Internal-Token", internalToken).GET().build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) throw new IllegalStateException("Auth unavailable");
            JsonNode data = mapper.readTree(response.body()).path("data");
            if (!data.isObject() || !userId.equals(data.path("id").asText())) {
                throw new IllegalStateException("Missing or mismatched user");
            }
            if (data.path("deactivated").asBoolean(false)) {
                throw new AppException(ShadowingErrorCode.FORBIDDEN);
            }
            return data.path("premiumActive").asBoolean(false)
                    || "ADMIN".equals(data.path("role").asText());
        } catch (AppException e) {
            throw e;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AppException(ShadowingErrorCode.AUTH_UNAVAILABLE);
        } catch (Exception e) {
            // Fail closed: auth lỗi không tự cấp Azure hoặc âm thầm hạ gói Premium.
            throw new AppException(ShadowingErrorCode.AUTH_UNAVAILABLE);
        }
    }

    public record ScoringOptions(boolean premium, boolean whisperAvailable, boolean azureAvailable) {}
}
