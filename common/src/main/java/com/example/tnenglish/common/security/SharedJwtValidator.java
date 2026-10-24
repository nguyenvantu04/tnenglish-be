package com.example.tnenglish.common.security;

import com.nimbusds.jose.JWSVerifier;
import com.nimbusds.jose.crypto.MACVerifier;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import lombok.extern.slf4j.Slf4j;
import org.springframework.util.StringUtils;

import java.util.Date;

/**
 * Kiểm tra JWT HS512 do api phát hành — dùng cho handshake STOMP.
 * Secret đọc từ cấu hình chung {@code tnenglish.jwt.secret-key} (trùng api).
 * Chỉ đọc/verify, không bao giờ tạo token.
 */
@Slf4j
public class SharedJwtValidator {

    private final String secretKey;

    public SharedJwtValidator(String secretKey) {
        this.secretKey = secretKey;
    }

    /** Token hợp lệ: chữ ký đúng + chưa hết hạn + đúng loại (access). */
    public boolean validateAccessToken(String token) {
        if (!StringUtils.hasText(token)) {
            return false;
        }
        try {
            SignedJWT signedJWT = SignedJWT.parse(token);
            JWSVerifier verifier = new MACVerifier(secretKey.getBytes());
            boolean signatureValid = signedJWT.verify(verifier);
            Date expiration = signedJWT.getJWTClaimsSet().getExpirationTime();
            boolean notExpired = expiration != null && expiration.after(new Date());
            Object tokenType = signedJWT.getJWTClaimsSet().getClaim("tokenType");
            return signatureValid && notExpired && "access".equals(tokenType);
        } catch (Exception e) {
            log.warn("Token không hợp lệ: {}", e.getMessage());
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
