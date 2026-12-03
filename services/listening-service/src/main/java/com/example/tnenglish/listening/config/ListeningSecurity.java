package com.example.tnenglish.listening.config;

import com.example.tnenglish.common.config.TnEnglishJwtProperties;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter;
import org.springframework.security.web.SecurityFilterChain;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;

/** Same public media/catalog contracts; account-state validation still wraps the managed decoder. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(TnEnglishJwtProperties.class)
public class ListeningSecurity {
    @Bean JwtDecoder listeningJwtDecoder(TnEnglishJwtProperties properties) {
        String secret = properties.getSecretKey();
        if (secret == null || secret.getBytes(StandardCharsets.UTF_8).length < 64)
            throw new IllegalStateException("JWT_SECRET_KEY requires at least 64 UTF-8 bytes");
        return NimbusJwtDecoder.withSecretKey(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HS512"))
                .macAlgorithm(MacAlgorithm.HS512).build();
    }
    @Bean("listeningSecurityFilterChain")
    SecurityFilterChain listeningSecurity(HttpSecurity http, JwtDecoder decoder) throws Exception {
        var authorities = new JwtGrantedAuthoritiesConverter();
        authorities.setAuthorityPrefix("ROLE_");
        authorities.setAuthoritiesClaimName("role");
        var converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(authorities);
        return http.csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/error", "/actuator/health", "/actuator/info", "/ws", "/ws/**", "/ws-shadow", "/ws-shadow/**").permitAll()
                        .requestMatchers(HttpMethod.GET, "/dictation-lessons/**", "/shadowing/audio/**", "/shadowing/lessons", "/shadowing/lessons/**",
                                "/shadowing/topics", "/shadowing/catalog-media/**", "/shadowing/personal-stream/**").permitAll()
                        .anyRequest().authenticated())
                .oauth2ResourceServer(oauth -> oauth.jwt(jwt -> jwt.decoder(decoder).jwtAuthenticationConverter(converter)))
                .build();
    }
}
