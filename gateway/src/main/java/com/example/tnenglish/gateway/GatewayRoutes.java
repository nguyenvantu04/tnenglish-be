package com.example.tnenglish.gateway;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.route.RouteLocator;
import org.springframework.cloud.gateway.route.builder.RouteLocatorBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration(proxyBeanMethods = false)
public class GatewayRoutes {

    @Bean
    RouteLocator backendRoutes(
            RouteLocatorBuilder builder,
            @Value("${services.api.url:http://localhost:8081}") String apiUrl) {
        return builder.routes()
                .route("api-websocket", route -> route
                        .path("/ws", "/ws/**")
                        .uri(apiUrl.replaceFirst("^http", "ws")))
                .route("api-service", route -> route
                        .path("/**")
                        .uri(apiUrl))
                .build();
    }
}
