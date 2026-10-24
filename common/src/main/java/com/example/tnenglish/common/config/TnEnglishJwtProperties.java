package com.example.tnenglish.common.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Cấu hình JWT dùng chung cho security + websocket của mọi service.
 *
 * <pre>
 * tnenglish:
 *   jwt:
 *     secret-key: ${JWT_SECRET_KEY:...}   # PHẢI trùng secret của api (HS512)
 * </pre>
 */
@Getter
@Setter
@ConfigurationProperties(prefix = "tnenglish.jwt")
public class TnEnglishJwtProperties {

    /** Secret HS512 dùng chung toàn hệ thống — trùng với jwt.secret-key của api. */
    private String secretKey;
}
