package com.example.tnenglish.speakingservice;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import static org.assertj.core.api.Assertions.assertThat;

class SpeakingStatusExceptionHandlerTest {
    private final SpeakingStatusExceptionHandler handler = new SpeakingStatusExceptionHandler();

    @Test
    void dependencyFailureKeepsUnavailableStatusWithoutLeakingInternalReason() {
        var response = handler.handleStatus(new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE, "Topic integration not configured: private endpoint/token"));
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.SERVICE_UNAVAILABLE);
        assertThat(response.getBody()).isNotNull();
        assertThat(response.getBody().code()).isEqualTo(503);
        assertThat(response.getBody().message()).doesNotContain("token", "endpoint", "Topic");
    }

    @Test
    void staleTopicValidationRemainsConflictRatherThanInternalServerError() {
        var response = handler.handleStatus(new ResponseStatusException(HttpStatus.CONFLICT, "internal details"));
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(response.getBody().code()).isEqualTo(409);
        assertThat(response.getBody().message()).doesNotContain("internal details");
    }
}
