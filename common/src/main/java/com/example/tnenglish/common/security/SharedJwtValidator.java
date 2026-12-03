package com.example.tnenglish.common.security;

import com.nimbusds.jwt.SignedJWT;
import java.nio.charset.StandardCharsets;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import lombok.extern.slf4j.Slf4j;
import org.springframework.util.StringUtils;

/**
 * Kiểm tra JWT HS512 do api phát hành — dùng cho handshake STOMP.
 * Secret đọc từ cấu hình chung {@code tnenglish.jwt.secret-key} (trùng api).
 * Chỉ đọc/verify, không bao giờ tạo token.
 */
@Slf4j
public class SharedJwtValidator {

    private final JwtDecoder decoder;

    /** Standalone signature validator retained for explicit non-Spring consumers. */
    public SharedJwtValidator(String secretKey) {
        this(NimbusJwtDecoder.withSecretKey(new SecretKeySpec(secretKey.getBytes(StandardCharsets.UTF_8), "HS512"))
                .macAlgorithm(MacAlgorithm.HS512).build());
    }

    /** Runtime uses the managed decoder, including live account-state enforcement. */
    public SharedJwtValidator(JwtDecoder decoder) {
        this.decoder = decoder;
    }

    /** Token hợp lệ: chữ ký đúng + chưa hết hạn + đúng loại (access). */
    public boolean validateAccessToken(String token) {
        if (!StringUtils.hasText(token)) {
            return false;
        }
        try {
            var jwt = decoder.decode(token);
            return jwt.getExpiresAt() != null && jwt.getExpiresAt().isAfter(java.time.Instant.now())
                    && "access".equals(jwt.getClaimAsString("tokenType"));
        } catch (Exception e) {
            log.debug("Token không hợp lệ hoặc quyền truy cập đã thay đổi");
            return false;
        }
    }

    /** Lấy claim userId từ token đã xác thực (null nếu parse lỗi). */
    public String getUserId(String token) {
        try {
            return SignedJWT.parse(token).getJWTClaimsSet().getStringClaim("userId");
        } catch (Exception e) {
            return null;
        }
    }
}
