package com.example.tnenglish.speakingservice.realtime;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.session.SessionEntity;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** LiveKit HS256 join claim; grants audio only, never room admin, data publishing or worker access. */
@Component
public class WebRtcTokens {
    private final WebRtcProperties properties;
    private final ObjectMapper mapper;
    public WebRtcTokens(WebRtcProperties properties, ObjectMapper mapper) {
        this.properties = properties; this.mapper = mapper;
    }
    public boolean enabled() { return properties.enabled(); }
    public boolean configured() { return properties.configured(); }
    public String model() { return properties.model(); }
    public String roomName(ConnectionEntity connection) { return "speaking-" + connection.getId(); }
    public String identity(ConnectionEntity connection) { return "learner-" + connection.getId(); }

    public Map<String, Object> grant(SessionEntity session, ConnectionEntity connection) {
        if (!properties.credentialsConfigured()) throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE);
        Instant now = Instant.now();
        Instant expiry = now.plusSeconds(60).isBefore(session.getDeadlineAt()) ? now.plusSeconds(60) : session.getDeadlineAt();
        try {
            String metadata = mapper.writeValueAsString(Map.of("sessionId", session.getId().toString(),
                    "connectionId", connection.getId().toString()));
            Map<String, Object> claims = new LinkedHashMap<>();
            claims.put("iss", properties.apiKey()); claims.put("sub", identity(connection));
            claims.put("nbf", now.minusSeconds(5).getEpochSecond()); claims.put("exp", expiry.getEpochSecond());
            claims.put("video", Map.of("roomJoin", true, "room", roomName(connection), "canPublish", true,
                    "canPublishSources", List.of("microphone"), "canSubscribe", true, "canPublishData", false,
                    "canUpdateOwnMetadata", false));
            // Each connection uses a new room, so room creation dispatch cannot be skipped by room reuse.
            claims.put("roomConfig", Map.of("agents", List.of(Map.of("agentName", properties.agentName(), "metadata", metadata)),
                    "maxParticipants", 2, "emptyTimeout", 30, "departureTimeout", 5));
            String unsigned = encoded(mapper.writeValueAsBytes(Map.of("alg", "HS256", "typ", "JWT"))) + "."
                    + encoded(mapper.writeValueAsBytes(claims));
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(properties.apiSecret().getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            String token = unsigned + "." + encoded(mac.doFinal(unsigned.getBytes(StandardCharsets.US_ASCII)));
            return Map.of("transport", "WEBRTC_AGENT", "provider", "livekit-gemini", "connectionId", connection.getId().toString(),
                    "endpoint", properties.url(), "accessToken", token, "expiresAt", expiry.toString(),
                    "deadlineAt", session.getDeadlineAt().toString(), "roomName", roomName(connection));
        } catch (Exception ex) { throw new AppException(SpeakingErrorCode.PROVIDER_UNAVAILABLE); }
    }
    private String encoded(byte[] value) { return Base64.getUrlEncoder().withoutPadding().encodeToString(value); }
}
