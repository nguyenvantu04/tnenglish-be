package com.example.tnenglish.speakingservice;

import com.example.tnenglish.speakingservice.session.SessionService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/** Chỉ service nội bộ gọi thẳng, không qua public gateway. */
@RestController
@RequestMapping("/internal/speaking")
public class SpeakingInternalController {
    private final SessionService sessions;
    private final SpeakingProperties properties;
    public SpeakingInternalController(SessionService sessions, SpeakingProperties properties) {
        this.sessions = sessions;
        this.properties = properties;
    }

    @GetMapping("/sessions/{id}/access")
    public ResponseEntity<Void> access(@PathVariable UUID id, @RequestHeader("X-Speaking-User") String userId,
                                      @RequestHeader(value = "X-Internal-Token", required = false) String token) {
        if (properties.internalToken().isBlank() || !properties.internalToken().equals(token)) return ResponseEntity.status(401).build();
        if (!userId.matches("[A-Za-z0-9-]{1,64}")) return ResponseEntity.badRequest().build();
        return sessions.accessible(userId, id) ? ResponseEntity.noContent().build() : ResponseEntity.notFound().build();
    }
}
