package com.example.tnenglish.common.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.ArrayList;
import java.util.List;

/**
 * Cấu hình security dùng chung (auto-config bật bằng {@code tnenglish.security.enabled=true}).
 *
 * <pre>
 * tnenglish:
 *   security:
 *     enabled: true
 *     permit-all: /error,/ws-shadow,/ws-shadow/**   # mọi method
 *     permit-get: /shadowing/audio/**               # riêng GET (file công khai kiểu UUID)
 * </pre>
 */
@Getter
@Setter
@ConfigurationProperties(prefix = "tnenglish.security")
public class TnEnglishSecurityProperties {

    /** Bật auto-config security của thư viện (mặc định tắt để service tự quyết định). */
    private boolean enabled = false;

    /** Pattern permitAll cho MỌI method (mặc định /error). */
    private List<String> permitAll = new ArrayList<>(List.of("/error"));

    /** Pattern permitAll riêng GET (vd serve file tĩnh công khai). */
    private List<String> permitGet = new ArrayList<>();
}
