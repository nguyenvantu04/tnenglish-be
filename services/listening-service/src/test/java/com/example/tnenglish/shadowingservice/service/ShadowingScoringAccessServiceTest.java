package com.example.tnenglish.shadowingservice.service;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.shadowingservice.exception.ShadowingErrorCode;
import com.example.tnenglish.shadowingservice.util.CurrentUserIdProvider;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.*;

/** Kiểm tra quyền bằng internal API local giả lập, không dùng key hay dịch vụ AI thật. */
class ShadowingScoringAccessServiceTest {
    HttpServer server;
    ShadowingScoringAccessService service;
    AzurePronunciationAssessor azure = mock(AzurePronunciationAssessor.class);
    GroqWhisperClient whisper = mock(GroqWhisperClient.class);
    AtomicReference<String> body = new AtomicReference<>();
    AtomicReference<String> token = new AtomicReference<>();
    int status = 200;

    @BeforeEach
    void setUp() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/internal/users/user-42/summary", exchange -> {
            token.set(exchange.getRequestHeaders().getFirst("X-Internal-Token"));
            byte[] bytes = body.get().getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(status, bytes.length);
            try (var output = exchange.getResponseBody()) { output.write(bytes); }
        });
        server.start();
        CurrentUserIdProvider currentUser = mock(CurrentUserIdProvider.class);
        when(currentUser.getCurrentUserId()).thenReturn("user-42");
        service = new ShadowingScoringAccessService(currentUser, azure, whisper,
                "http://127.0.0.1:" + server.getAddress().getPort(), "test-internal-token");
    }

    @AfterEach
    void tearDown() { server.stop(0); }

    @Test
    void freeUsesAuthoritativePremiumActiveNotPlanName() {
        body.set("{\"data\":{\"id\":\"user-42\",\"plan\":\"PREMIUM\",\"premiumActive\":false,\"role\":\"USER\"}}");
        assertThat(service.hasPremium()).isFalse();
        assertThat(token.get()).isEqualTo("test-internal-token");
    }

    @Test
    void premiumOptionsIncludeConfigurationAvailability() {
        body.set("{\"data\":{\"id\":\"user-42\",\"premiumActive\":true,\"role\":\"USER\"}}");
        when(azure.isConfigured()).thenReturn(true);
        when(whisper.isConfigured()).thenReturn(true);
        var options = service.options();
        assertThat(options.premium()).isTrue();
        assertThat(options.azureAvailable()).isTrue();
        assertThat(options.whisperAvailable()).isTrue();
    }

    @Test
    void adminMatchesExistingPremiumAccessPolicy() {
        body.set("{\"data\":{\"id\":\"user-42\",\"premiumActive\":false,\"role\":\"ADMIN\"}}");
        assertThat(service.hasPremium()).isTrue();
    }

    @Test
    void deactivatedUserIsForbidden() {
        body.set("{\"data\":{\"id\":\"user-42\",\"premiumActive\":true,\"deactivated\":true}}");
        assertThatThrownBy(service::hasPremium).isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode()).isEqualTo(ShadowingErrorCode.FORBIDDEN);
    }

    @Test
    void authFailureIsExplicitNotSilentDowngradeOrAccessGrant() {
        status = 503;
        body.set("{}");
        assertThatThrownBy(service::hasPremium).isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode()).isEqualTo(ShadowingErrorCode.AUTH_UNAVAILABLE);
    }

    @Test
    void missingUserFailsClosed() {
        body.set("{\"data\":null}");
        assertThatThrownBy(service::hasPremium).isInstanceOf(AppException.class)
                .extracting(e -> ((AppException) e).getErrorCode()).isEqualTo(ShadowingErrorCode.AUTH_UNAVAILABLE);
    }
}
