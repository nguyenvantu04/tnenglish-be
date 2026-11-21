package com.example.tnenglish.gateway;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.cloud.gateway.route.Route;
import org.springframework.cloud.gateway.route.RouteLocator;
import org.springframework.mock.http.server.reactive.MockServerHttpRequest;
import org.springframework.mock.web.server.MockServerWebExchange;
import org.springframework.test.context.TestPropertySource;
import reactor.core.publisher.Mono;

import java.time.Duration;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@TestPropertySource(properties = {
        "services.vocabulary.url=http://127.0.0.1:8085",
        "services.api.url=http://127.0.0.1:8081",
        "services.auth.url=http://127.0.0.1:8083"
})
class GatewayRouteOwnershipTest {
    @Autowired
    RouteLocator routeLocator;

    @Test
    void newVocabularyNamespaceIsBeforeApiCatchAllAndDoesNotStealLegacyOrInternal() {
        List<Route> routes = routeLocator.getRoutes().collectList().block(Duration.ofSeconds(5));
        assertThat(routes).isNotNull();
        List<String> ids = routes.stream().map(Route::getId).toList();
        assertThat(ids).contains("vocabulary-service", "api-service", "auth-service");
        assertThat(ids.indexOf("vocabulary-service")).isLessThan(ids.indexOf("api-service"));

        assertThat(matchingId("/vocabulary/collections")).isEqualTo("vocabulary-service");
        assertThat(matchingId("/vocabulary/admin/collections")).isEqualTo("vocabulary-service");
        assertThat(matchingId("/vocabulary-sets")).isEqualTo("api-service");
        assertThat(matchingId("/word-sets")).isEqualTo("api-service");
        assertThat(matchingId("/vocabularies")).isEqualTo("api-service");
        assertThat(matchingId("/categories")).isEqualTo("api-service");
        assertThat(matchingId("/admin/categories")).isEqualTo("api-service");
        assertThat(matchingId("/admin/users")).isEqualTo("auth-service");
        assertThat(matchingId("/me/daily-activities")).isEqualTo("api-service");
        assertThat(matchingId("/me/vocabulary-progress")).isEqualTo("api-service");
        assertThat(matchingId("/premium/register")).isEqualTo("api-service");
        assertThat(matchingId("/internal/vocabulary/stats/overview")).isEqualTo("block-internal");
        assertThat(matchingId("/internal/topics/snapshot")).isEqualTo("block-internal");
        assertThat(matchingId("/internal/topics/validate")).isEqualTo("block-internal");
        assertThat(matchingId("/admin/topics")).isEqualTo("api-service");
        assertThat(matchingId("/admin/dictation-lessons/topics/1")).isEqualTo("dictation-service");
        assertThat(matchingId("/admin/vocabulary-sets")).isEqualTo("api-service");
    }

    private String matchingId(String path) {
        List<Route> routes = routeLocator.getRoutes().collectList().block(Duration.ofSeconds(5));
        MockServerWebExchange exchange = MockServerWebExchange.from(MockServerHttpRequest.get(path).build());
        return routes.stream()
                .filter(route -> Boolean.TRUE.equals(Mono.from(route.getPredicate().apply(exchange)).block(Duration.ofSeconds(2))))
                .map(Route::getId)
                .findFirst()
                .orElseThrow(() -> new AssertionError("No route matched " + path));
    }
}
