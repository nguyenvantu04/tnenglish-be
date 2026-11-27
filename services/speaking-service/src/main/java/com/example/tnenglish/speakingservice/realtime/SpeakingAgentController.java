package com.example.tnenglish.speakingservice.realtime;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.session.SessionService;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Separate service credential: never accept a learner JWT or the general access-check credential here. */
@RestController
@RequestMapping("/internal/speaking/agent/sessions/{id}/connections/{connectionId}")
public class SpeakingAgentController {
    private final SessionService sessions;
    private final WebRtcProperties properties;
    public SpeakingAgentController(SessionService sessions, WebRtcProperties properties) {
        this.sessions = sessions; this.properties = properties;
    }
    @PostMapping("/context")
    public ResponseEntity<Map<String, Object>> context(@RequestHeader("X-Speaking-Agent-Token") String token,
                                                       @RequestHeader("X-Speaking-Worker-Id") UUID workerId,
                                                       @PathVariable UUID id, @PathVariable UUID connectionId) {
        authorize(token);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(sessions.agentContext(id, connectionId, workerId));
    }
    @PostMapping("/events")
    public ResponseEntity<Map<String, Object>> events(@RequestHeader("X-Speaking-Agent-Token") String token,
                                                      @RequestHeader("X-Speaking-Worker-Id") UUID workerId,
                                                      @PathVariable UUID id, @PathVariable UUID connectionId,
                                                      @RequestBody Batch batch) {
        authorize(token);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(sessions.agentEvents(id, connectionId, workerId, batch.events()));
    }
    @PostMapping("/close")
    public ResponseEntity<Map<String, Object>> close(@RequestHeader("X-Speaking-Agent-Token") String token,
                                                     @RequestHeader("X-Speaking-Worker-Id") UUID workerId,
                                                     @PathVariable UUID id, @PathVariable UUID connectionId,
                                                     @RequestBody Close body) {
        authorize(token);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(sessions.agentClose(id, connectionId, workerId, body.complete()));
    }
    public record Close(boolean complete) {}

    private void authorize(String token) {
        // Keep the authenticated final drain/close available after the emergency enable flag is switched off.
        // Context independently checks readiness and stops paid media; credentials must remain for the grace window.
        if (properties.agentToken() == null || properties.agentToken().length() < 32 || token == null || !MessageDigest.isEqual(
                properties.agentToken().getBytes(StandardCharsets.UTF_8), token.getBytes(StandardCharsets.UTF_8))) {
            throw new AppException(SpeakingErrorCode.FORBIDDEN);
        }
    }
    public record Batch(List<SessionService.IncomingEvent> events) {}
}
