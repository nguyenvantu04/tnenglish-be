package com.example.tnenglish.vocabularyservice.config;

import com.example.tnenglish.common.config.TnEnglishJwtProperties;
import com.example.tnenglish.vocabularyservice.catalog.domain.CatalogAccessPolicy;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter;
import org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationFilter;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.security.web.SecurityFilterChain;

import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.Map;

@Configuration
@EnableMethodSecurity
@EnableConfigurationProperties(TnEnglishJwtProperties.class)
public class VocabularySecurityConfiguration {

    @Bean
    CatalogAccessPolicy catalogAccessPolicy() {
        return new CatalogAccessPolicy();
    }

    @Bean
    JwtDecoder vocabularyJwtDecoder(TnEnglishJwtProperties properties) {
        String secret = properties.getSecretKey();
        if (secret == null || secret.length() < 64) {
            throw new IllegalStateException("JWT_SECRET_KEY must be at least 64 characters and must not use a default");
        }
        SecretKeySpec key = new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HS512");
        return NimbusJwtDecoder.withSecretKey(key).macAlgorithm(MacAlgorithm.HS512).build();
    }

    @Bean
    JwtAuthenticationConverter vocabularyJwtAuthenticationConverter() {
        JwtGrantedAuthoritiesConverter authorities = new JwtGrantedAuthoritiesConverter();
        authorities.setAuthorityPrefix("ROLE_");
        authorities.setAuthoritiesClaimName("role");
        JwtAuthenticationConverter converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(authorities);
        converter.setPrincipalClaimName("userId");
        return converter;
    }

    @Bean
    InternalServiceAuthenticationFilter internalServiceAuthenticationFilter(
            @Value("${app.vocabulary.internal-token:}") String internalToken) {
        return new InternalServiceAuthenticationFilter(internalToken);
    }

    /**
     * Filter @Bean bị servlet container tự đăng ký. Tắt registration đó để filter chỉ chạy
     * một lần trong SecurityFilterChain, không chạy thêm ngoài chain.
     */
    @Bean
    FilterRegistrationBean<InternalServiceAuthenticationFilter> internalServiceAuthenticationFilterRegistration(
            InternalServiceAuthenticationFilter filter) {
        FilterRegistrationBean<InternalServiceAuthenticationFilter> registration = new FilterRegistrationBean<>(filter);
        registration.setEnabled(false);
        return registration;
    }

    @Bean
    SecurityFilterChain vocabularySecurityFilterChain(
            HttpSecurity http,
            JwtDecoder vocabularyJwtDecoder,
            JwtAuthenticationConverter vocabularyJwtAuthenticationConverter,
            InternalServiceAuthenticationFilter internalFilter,
            ObjectMapper objectMapper) throws Exception {
        return http
                .csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/error", "/actuator/health", "/actuator/health/**", "/actuator/info").permitAll()
                        .requestMatchers(HttpMethod.GET,
                                "/vocabulary/dictionary/**",
                                "/vocabulary/shared/word-sets/{token}",
                                "/vocabulary/wordlist-images/{file}",
                                "/vocabulary/collections",
                                "/vocabulary/collections/**",
                                "/vocabulary/topics",
                                "/vocabulary/classification",
                                "/vocabulary/categories",
                                "/vocabulary/categories/**",
                                "/vocabulary-sets",
                                "/vocabulary-sets/**").permitAll()
                        .requestMatchers(
                                "/vocabulary/admin/**",
                                "/admin/vocabulary-sets/**",
                                "/admin/word-sets/**",
                                "/admin/vocabularies/**").authenticated()
                        .requestMatchers("/internal/**").hasRole("INTERNAL_SERVICE")
                        .anyRequest().authenticated())
                .exceptionHandling(ex -> ex
                        .authenticationEntryPoint((request, response, authException) -> write(
                                response, objectMapper, 401, "AUTH_REQUIRED", "Bạn cần đăng nhập để xem nội dung này"))
                        .accessDeniedHandler((request, response, accessDeniedException) -> write(
                                response, objectMapper, 403, "FORBIDDEN", "Không có quyền truy cập")))
                .oauth2ResourceServer(oauth2 -> oauth2.jwt(jwt -> jwt
                        .decoder(vocabularyJwtDecoder)
                        .jwtAuthenticationConverter(vocabularyJwtAuthenticationConverter)))
                .addFilterAfter(internalFilter, BearerTokenAuthenticationFilter.class)
                .build();
    }

    private static void write(
            jakarta.servlet.http.HttpServletResponse response,
            ObjectMapper objectMapper,
            int status,
            String domainCode,
            String message) throws java.io.IOException {
        response.setStatus(status);
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        response.setHeader("X-Domain-Code", domainCode);
        objectMapper.writeValue(response.getWriter(), Map.of(
                "message", message,
                "code", status));
    }
}
