package com.example.tnenglish.common.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Cấu hình STOMP websocket dùng chung (auto-config bật bằng
 * {@code tnenglish.websocket.enabled=true}).
 *
 * <pre>
 * tnenglish:
 *   websocket:
 *     enabled: true
 *     endpoint: /ws-shadow      # endpoint riêng của service
 * </pre>
 */
@Getter
@Setter
@ConfigurationProperties(prefix = "tnenglish.websocket")
public class TnEnglishWebSocketProperties {

    /** Bật auto-config STOMP broker của thư viện. */
    private boolean enabled = false;

    /** Đường dẫn endpoint đăng ký STOMP (mỗi service dùng tên riêng, vd /ws-shadow). */
    private String endpoint = "/ws";
}
