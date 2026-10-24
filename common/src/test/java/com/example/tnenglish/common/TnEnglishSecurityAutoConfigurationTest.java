package com.example.tnenglish.common;

import com.example.tnenglish.common.autoconfigure.TnEnglishSecurityAutoConfiguration;
import com.example.tnenglish.common.config.TnEnglishSecurityProperties;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.autoconfigure.security.servlet.SecurityAutoConfiguration;
import org.springframework.boot.autoconfigure.web.servlet.WebMvcAutoConfiguration;
import org.springframework.boot.test.context.runner.WebApplicationContextRunner;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.web.SecurityFilterChain;

import static org.assertj.core.api.Assertions.assertThat;

/** Kiểm tra auto-config security: bật/tắt đúng cờ, nhường quyền khi service tự cấu hình. */
class TnEnglishSecurityAutoConfigurationTest {

    private static final String SECRET =
            "your-256-bit-secret-key-at-least-64-characters-long-for-hs512-signing";

    private final WebApplicationContextRunner runner = new WebApplicationContextRunner()
            .withPropertyValues("tnenglish.jwt.secret-key=" + SECRET)
            .withConfiguration(AutoConfigurations.of(
                    SecurityAutoConfiguration.class,
                    WebMvcAutoConfiguration.class,
                    TnEnglishSecurityAutoConfiguration.class));

    @Test
    @DisplayName("enabled=true → có SecurityFilterChain + JwtDecoder của thư viện")
    void enablesSecurityWhenFlagOn() {
        runner.withPropertyValues("tnenglish.security.enabled=true")
                .run(context -> {
                    assertThat(context).hasBean("tnEnglishSecurityFilterChain");
                    assertThat(context).hasBean("tnEnglishJwtDecoder");
                    assertThat(context.getBean(JwtDecoder.class)).isNotNull();
                    assertThat(context).hasSingleBean(SecurityFilterChain.class);
                });
    }

    @Test
    @DisplayName("Mặc định (không bật cờ) → KHÔNG đăng ký bean security của thư viện")
    void noSecurityWhenFlagOff() {
        runner.run(context ->
                assertThat(context).doesNotHaveBean("tnEnglishSecurityFilterChain"));
    }

    @Test
    @DisplayName("Service tự khai báo SecurityFilterChain → thư viện nhường quyền")
    void backsOffWhenServiceDefinesOwnChain() {
        runner.withPropertyValues("tnenglish.security.enabled=true")
                .withBean("customSecurityFilterChain", SecurityFilterChain.class,
                        () -> org.mockito.Mockito.mock(SecurityFilterChain.class))
                .run(context -> {
                    assertThat(context).doesNotHaveBean("tnEnglishSecurityFilterChain");
                    assertThat(context).hasBean("customSecurityFilterChain");
                });
    }

    @Test
    @DisplayName("permit lists bind từ yaml (chuỗi phân cách phẩy)")
    void bindsPermitLists() {
        runner.withPropertyValues(
                        "tnenglish.security.enabled=true",
                        "tnenglish.security.permit-all=/error,/ws-myapp,/ws-myapp/**",
                        "tnenglish.security.permit-get=/myapp/files/**")
                .run(context -> {
                    TnEnglishSecurityProperties props =
                            context.getBean(TnEnglishSecurityProperties.class);
                    assertThat(props.getPermitAll())
                            .containsExactly("/error", "/ws-myapp", "/ws-myapp/**");
                    assertThat(props.getPermitGet()).containsExactly("/myapp/files/**");
                });
    }
}
