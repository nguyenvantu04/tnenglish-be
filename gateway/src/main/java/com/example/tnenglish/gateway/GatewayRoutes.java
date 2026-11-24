package com.example.tnenglish.gateway;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.route.RouteLocator;
import org.springframework.cloud.gateway.route.builder.RouteLocatorBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration(proxyBeanMethods = false)
public class GatewayRoutes {

    /**
     * Thứ tự route = độ ưu tiên. Route cụ thể phải đứng TRƯỚC catch-all /** của api.
     *
     * <p>Vocabulary đã cutover hoàn toàn sang microservice và chỉ công khai namespace
     * {@code /vocabulary/**}. Các URL legacy như {@code /vocabulary-sets},
     * {@code /word-sets}, {@code /vocabularies} và {@code /me/vocabulary-progress}
     * không còn được route. {@code /categories} vẫn thuộc API chính vì dictation còn dùng.
     */
    @Bean
    RouteLocator backendRoutes(
            RouteLocatorBuilder builder,
            @Value("${services.api.url:http://localhost:8081}") String apiUrl,
            @Value("${services.shadowing.url:http://localhost:8082}") String shadowingUrl,
            @Value("${services.auth.url:http://localhost:8083}") String authUrl,
            @Value("${services.dictation.url:http://localhost:8084}") String dictationUrl,
            @Value("${services.vocabulary.url:http://localhost:8085}") String vocabularyUrl,
            @Value("${services.speaking.url:http://localhost:8086}") String speakingUrl) {
        return builder.routes()
                .route("block-internal", route -> route.path("/internal", "/internal/**")
                        .filters(filters -> filters.setStatus(404))
                        .uri("no://op"))
                .route("dictation-websocket", route -> route
                        .path("/ws", "/ws/**")
                        .uri(dictationUrl.replaceFirst("^http", "ws")))
                .route("dictation-service", route -> route
                        .path("/dictation-lessons/**", "/admin/dictation-lessons/**")
                        .uri(dictationUrl))
                .route("shadowing-websocket", route -> route
                        .path("/ws-shadow", "/ws-shadow/**")
                        .uri(shadowingUrl.replaceFirst("^http", "ws")))
                // Identity: /admin/users phải đứng TRƯỚC route /shadowing và catch-all.
                .route("auth-service", route -> route
                        .path("/auth/**", "/oauth2/**", "/login/oauth2/**",
                                "/users/**", "/admin/users/**")
                        .uri(authUrl))
                .route("shadowing-service", route -> route
                        .path("/shadowing/**")
                        .uri(shadowingUrl))
                .route("vocabulary-service", route -> route
                        .path("/vocabulary", "/vocabulary/**")
                        .uri(vocabularyUrl))
                .route("speaking-service", route -> route
                        .path("/speaking/**", "/admin/speaking/**")
                        .uri(speakingUrl))
                .route("api-service", route -> route
                        .path("/**")
                        .uri(apiUrl))
                .build();
    }
}
