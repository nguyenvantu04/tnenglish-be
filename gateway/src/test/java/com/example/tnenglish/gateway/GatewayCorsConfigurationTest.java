package com.example.tnenglish.gateway;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.http.server.reactive.MockServerHttpRequest;
import org.springframework.mock.web.server.MockServerWebExchange;
import reactor.core.publisher.Mono;

import java.time.Duration;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class GatewayCorsConfigurationTest {
    @Test
    void explicitlyConfiguredLocalOriginsAllowCredentialedPreflight() {
        var filter = new GatewayCorsConfiguration().corsWebFilter(
                List.of("http://localhost:4200", "http://localhost:4201"));
        for (String origin : List.of("http://localhost:4200", "http://localhost:4201")) {
            var exchange = MockServerWebExchange.from(MockServerHttpRequest.options("http://localhost:8080/auth/refresh")
                    .header(HttpHeaders.ORIGIN, origin)
                    .header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "POST")
                    .header(HttpHeaders.ACCESS_CONTROL_REQUEST_HEADERS, "content-type"));
            filter.filter(exchange, ignored -> Mono.empty()).block(Duration.ofSeconds(2));
            assertThat(exchange.getResponse().getHeaders().getAccessControlAllowOrigin()).isEqualTo(origin);
            assertThat(exchange.getResponse().getHeaders().getAccessControlAllowCredentials()).isTrue();
        }
    }

    @Test
    void unknownOriginIsNotAllowedOrReflected() {
        var filter = new GatewayCorsConfiguration().corsWebFilter(List.of("http://localhost:4200"));
        var exchange = MockServerWebExchange.from(MockServerHttpRequest.options("http://localhost:8080/auth/refresh")
                .header(HttpHeaders.ORIGIN, "https://untrusted.example")
                .header(HttpHeaders.ACCESS_CONTROL_REQUEST_METHOD, "POST"));
        filter.filter(exchange, ignored -> Mono.empty()).block(Duration.ofSeconds(2));
        assertThat(exchange.getResponse().getHeaders().getAccessControlAllowOrigin()).isNull();
        assertThat(exchange.getResponse().getStatusCode().value()).isEqualTo(403);
    }
}
