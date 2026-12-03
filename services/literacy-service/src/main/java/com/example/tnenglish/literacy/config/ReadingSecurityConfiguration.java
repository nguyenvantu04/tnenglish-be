package com.example.tnenglish.literacy.config;

import com.example.tnenglish.common.config.TnEnglishJwtProperties;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import javax.crypto.spec.SecretKeySpec;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.oauth2.server.resource.authentication.*;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.filter.OncePerRequestFilter;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.*;

@Configuration
@EnableMethodSecurity
@EnableConfigurationProperties(TnEnglishJwtProperties.class)
public class ReadingSecurityConfiguration {
    @Bean("readingJwtDecoder") JwtDecoder readingJwtDecoder(TnEnglishJwtProperties properties) {
        String secret = properties.getSecretKey();
        if (secret == null || secret.getBytes(StandardCharsets.UTF_8).length < 64)
            throw new IllegalStateException("JWT_SECRET_KEY requires at least 64 UTF-8 bytes");
        return NimbusJwtDecoder.withSecretKey(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HS512"))
                .macAlgorithm(MacAlgorithm.HS512).build();
    }
    @Bean @org.springframework.core.annotation.Order(10)
    SecurityFilterChain readingSecurity(HttpSecurity http, @org.springframework.beans.factory.annotation.Qualifier("readingJwtDecoder") JwtDecoder decoder, ObjectMapper json) throws Exception {
        var authorities = new JwtGrantedAuthoritiesConverter();
        authorities.setAuthorityPrefix("ROLE_");
        authorities.setAuthoritiesClaimName("role");
        var converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(authorities);
        converter.setPrincipalClaimName("userId");
        return http.securityMatcher("/reading", "/reading/**").csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth.requestMatchers("/error", "/actuator/health", "/actuator/info").permitAll()
                        .requestMatchers("/reading/admin", "/reading/admin/**").hasRole("ADMIN")
                        .requestMatchers("/reading", "/reading/**").authenticated().anyRequest().denyAll())
                .exceptionHandling(errors -> errors
                        .authenticationEntryPoint((request,response,error) -> failure(response,json,401,"AUTH_REQUIRED"))
                        .accessDeniedHandler((request,response,error) -> failure(response,json,403,"FORBIDDEN")))
                .oauth2ResourceServer(oauth -> oauth.jwt(jwt -> jwt.decoder(decoder).jwtAuthenticationConverter(converter)))
                .build();
    }
    private static void failure(HttpServletResponse response, ObjectMapper json, int status, String code) throws IOException {
        response.setStatus(status); response.setContentType("application/json"); response.setHeader("X-Domain-Code",code);
        json.writeValue(response.getWriter(), Map.of("code",status,"message",code));
    }
    /** Reject oversized chunked as well as Content-Length bodies before Jackson allocation. */
    @Bean OncePerRequestFilter readingBodyLimit() {
        return new OncePerRequestFilter() {
            @Override protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
                    throws ServletException, IOException {
                if (!request.getRequestURI().startsWith("/reading") || !("POST".equals(request.getMethod()) || "PUT".equals(request.getMethod()))) {
                    chain.doFilter(request,response); return;
                }
                if (request.getContentLengthLong() > 524288) { response.sendError(413); return; }
                byte[] body = request.getInputStream().readNBytes(524289);
                if (body.length > 524288) { response.sendError(413); return; }
                chain.doFilter(new HttpServletRequestWrapper(request) {
                    @Override public jakarta.servlet.ServletInputStream getInputStream() {
                        var input = new java.io.ByteArrayInputStream(body);
                        return new jakarta.servlet.ServletInputStream() {
                            public int read() { return input.read(); }
                            public boolean isFinished() { return input.available()==0; }
                            public boolean isReady() { return true; }
                            public void setReadListener(jakarta.servlet.ReadListener listener) { }
                        };
                    }
                    @Override public java.io.BufferedReader getReader() {
                        return new java.io.BufferedReader(new java.io.InputStreamReader(getInputStream(),StandardCharsets.UTF_8));
                    }
                },response);
            }
        };
    }
}
