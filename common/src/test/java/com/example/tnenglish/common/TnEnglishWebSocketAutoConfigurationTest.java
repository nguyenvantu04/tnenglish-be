package com.example.tnenglish.common;

import com.example.tnenglish.common.autoconfigure.TnEnglishWebSocketAutoConfiguration;
import com.example.tnenglish.common.security.SharedJwtValidator;
import com.example.tnenglish.common.websocket.JwtHandshakeInterceptor;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.test.context.runner.WebApplicationContextRunner;

import static org.assertj.core.api.Assertions.assertThat;

/** Kiểm tra auto-config STOMP websocket dùng chung. */
class TnEnglishWebSocketAutoConfigurationTest {

    private static final String SECRET =
            "your-256-bit-secret-key-at-least-64-characters-long-for-hs512-signing";

    private final WebApplicationContextRunner runner = new WebApplicationContextRunner()
            .withPropertyValues("tnenglish.jwt.secret-key=" + SECRET)
            .withConfiguration(AutoConfigurations.of(TnEnglishWebSocketAutoConfiguration.class));

    @Test
    @DisplayName("enabled=true + endpoint → đủ bộ bean STOMP (validator, interceptor, configurer)")
    void registersWebsocketBeans() {
        runner.withPropertyValues(
                        "tnenglish.websocket.enabled=true",
                        "tnenglish.websocket.endpoint=/ws-shadow")
                .run(context -> {
                    assertThat(context).hasBean("tnEnglishStompConfigurer");
                    assertThat(context).hasSingleBean(SharedJwtValidator.class);
                    assertThat(context).hasSingleBean(JwtHandshakeInterceptor.class);
                });
    }

    @Test
    @DisplayName("Không bật cờ → không đăng ký gì")
    void noBeansWhenDisabled() {
        runner.run(context -> {
            assertThat(context).doesNotHaveBean("tnEnglishStompConfigurer");
            assertThat(context).doesNotHaveBean(SharedJwtValidator.class);
        });
    }
}
