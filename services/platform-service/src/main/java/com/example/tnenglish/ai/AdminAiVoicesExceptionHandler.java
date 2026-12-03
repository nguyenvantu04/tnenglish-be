package com.example.tnenglish.ai;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;
import java.util.Set;

/** Preserve voice-domain statuses without changing exception semantics of unrelated controllers. */
@RestControllerAdvice(assignableTypes=AdminAiVoicesController.class)
@Order(Ordered.HIGHEST_PRECEDENCE)
public class AdminAiVoicesExceptionHandler {
    private static final Set<String> SAFE=Set.of("VOICE_INVALID","VOICE_UNAVAILABLE","VOICE_POLICY_CONFLICT",
            "VOICE_VERIFICATION_REQUIRED","VOICE_SAMPLE_MISSING","VOICE_BUSY","VOICE_TIMEOUT","VOICE_AUTH_FAILED",
            "VOICE_RATE_LIMITED","VOICE_NOT_SUPPORTED","VOICE_PROVIDER_ERROR","VOICE_TRANSPORT_ERROR",
            "VOICE_INVALID_AUDIO","VOICE_AUDIO_TOO_LARGE");
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ApiResponse<Void>> handle(ResponseStatusException ex) {
        String code=ex.getReason()!=null && SAFE.contains(ex.getReason())?ex.getReason():"VOICE_UNAVAILABLE";
        return ResponseEntity.status(ex.getStatusCode()).cacheControl(CacheControl.noStore())
                .body(ApiResponse.error(code,ex.getStatusCode().value()));
    }
}
