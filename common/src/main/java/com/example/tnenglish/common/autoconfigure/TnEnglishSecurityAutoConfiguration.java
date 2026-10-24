package com.example.tnenglish.common.autoconfigure;

import com.example.tnenglish.common.config.TnEnglishJwtProperties;
import com.example.tnenglish.common.config.TnEnglishSecurityProperties;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.web.SecurityFilterChain;

import javax.crypto.spec.SecretKeySpec;

/**
 * Security CHUẨN cho mọi microservice web TnEnglish: stateless + JWT HS512
 * (cùng secret với api qua {@code tnenglish.jwt.secret-key}).
 *
 * <p>Service chỉ cần khai báo dependency thư viện + yaml:
 * <pre>
 * tnenglish:
 *   jwt:
 *     secret-key: ${JWT_SECRET_KEY:...}
 *   security:
 *     enabled: true
 *     permit-all: /error,/ws-myapp/**
 *     permit-get: /myapp/files/**
 * </pre>
 * KHÔNG phải viết lại SecurityConfig. Service muốn tự chủ hoàn toàn thì
 * không bật cờ này, hoặc tự khai báo bean {@code SecurityFilterChain} —
 * {@code @ConditionalOnMissingBean} sẽ nhường quyền.
 *
 * <p>Đặt BEFORE security auto-config của Boot: nếu chạy sau, Boot đã đăng ký
 * default securityFilterChain trước thì chain của thư viện bị
 * {@code @ConditionalOnMissingBean} loại bỏ (mặc định mutual back-off).
 */
@AutoConfiguration(beforeName = {
        "org.springframework.boot.autoconfigure.security.servlet.SecurityAutoConfiguration",
        "org.springframework.boot.autoconfigure.security.oauth2.resource.servlet.OAuth2ResourceServerAutoConfiguration"
})
@ConditionalOnWebApplication(type = ConditionalOnWebApplication.Type.SERVLET)
@ConditionalOnProperty(prefix = "tnenglish.security", name = "enabled", havingValue = "true")
@EnableConfigurationProperties({TnEnglishJwtProperties.class, TnEnglishSecurityProperties.class})
@EnableWebSecurity
public class TnEnglishSecurityAutoConfiguration {

    @Bean
    @ConditionalOnMissingBean
    JwtDecoder tnEnglishJwtDecoder(TnEnglishJwtProperties jwtProperties) {
        SecretKeySpec secretKeySpec =
                new SecretKeySpec(jwtProperties.getSecretKey().getBytes(), "HS512");
        return NimbusJwtDecoder.withSecretKey(secretKeySpec)
                .macAlgorithm(MacAlgorithm.HS512)
                .build();
    }

    @Bean
    @ConditionalOnMissingBean
    SecurityFilterChain tnEnglishSecurityFilterChain(
            HttpSecurity http,
            TnEnglishSecurityProperties properties,
            JwtDecoder jwtDecoder) throws Exception {
        return http
                .csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> {
                    if (!properties.getPermitAll().isEmpty()) {
                        auth.requestMatchers(properties.getPermitAll().toArray(String[]::new))
                                .permitAll();
                    }
                    if (!properties.getPermitGet().isEmpty()) {
                        auth.requestMatchers(HttpMethod.GET,
                                        properties.getPermitGet().toArray(String[]::new))
                                .permitAll();
                    }
                    auth.anyRequest().authenticated();
                })
                .oauth2ResourceServer(oauth2 -> oauth2.jwt(jwt -> jwt
                        .decoder(jwtDecoder)
                        // Map claim "role" thành ROLE_xxx — @PreAuthorize("hasRole('ADMIN')") cần điều này
                        // (converter mặc định của Spring đọc scope/scp, không đọc role).
                        .jwtAuthenticationConverter(tnEnglishJwtAuthenticationConverter())))
                .build();
    }

    @Bean
    @ConditionalOnMissingBean(name = "tnEnglishJwtAuthenticationConverter")
    org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter
    tnEnglishJwtAuthenticationConverter() {
        var authoritiesConverter =
                new org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter();
        authoritiesConverter.setAuthorityPrefix("ROLE_");
        authoritiesConverter.setAuthoritiesClaimName("role");
        var converter =
                new org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(authoritiesConverter);
        return converter;
    }
}
