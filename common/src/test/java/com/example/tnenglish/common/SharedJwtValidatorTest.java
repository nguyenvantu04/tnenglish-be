package com.example.tnenglish.common;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import com.example.tnenglish.common.security.SharedJwtValidator;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.Date;

import static org.assertj.core.api.Assertions.assertThat;

/** Kiểm tra validator JWT HS512 dùng chung (cùng cơ chế token với api). */
class SharedJwtValidatorTest {

    private static final String SECRET =
            "your-256-bit-secret-key-at-least-64-characters-long-for-hs512-signing";

    private final SharedJwtValidator validator = new SharedJwtValidator(SECRET);

    /** Sinh token y hệt JwtImplement của api (HS512 + claims userId/tokenType). */
    private String token(String secret, String userId, String tokenType, long ttlMillis)
            throws Exception {
        JWTClaimsSet claims = new JWTClaimsSet.Builder()
                .subject("tester")
                .claim("userId", userId)
                .claim("tokenType", tokenType)
                .issuer("tnenglish")
                .issueTime(new Date())
                .expirationTime(new Date(System.currentTimeMillis() + ttlMillis))
                .build();
        SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS512), claims);
        jwt.sign(new MACSigner(secret.getBytes()));
        return jwt.serialize();
    }

    @Test
    @DisplayName("Access token hợp lệ: chữ ký + hạn + đúng loại")
    void acceptsValidAccessToken() throws Exception {
        String token = token(SECRET, "user-1", "access", 60_000);

        assertThat(validator.validateAccessToken(token)).isTrue();
        assertThat(validator.getUserId(token)).isEqualTo("user-1");
    }

    @Test
    @DisplayName("Sai secret → từ chối")
    void rejectsWrongSecret() throws Exception {
        // Secret sai cũng phải đủ ≥64 byte vì HS512 yêu cầu key 512-bit
        // (ngắn hơn sẽ bị MACSigner từ chối hỗ trợ HS512 ngay khi sign).
        String wrongSecret = "w".repeat(64);
        String token = token(wrongSecret, "u", "access", 60_000);
        assertThat(validator.validateAccessToken(token)).isFalse();
    }

    @Test
    @DisplayName("Refresh token → từ chối (chỉ nhận access)")
    void rejectsRefreshToken() throws Exception {
        String token = token(SECRET, "user-1", "refresh", 60_000);
        assertThat(validator.validateAccessToken(token)).isFalse();
    }

    @Test
    @DisplayName("Token hết hạn → từ chối")
    void rejectsExpiredToken() throws Exception {
        String token = token(SECRET, "user-1", "access", -1_000);
        assertThat(validator.validateAccessToken(token)).isFalse();
    }

    @Test
    @DisplayName("Chuỗi rác → từ chối, không ném exception")
    void rejectsGarbage() {
        assertThat(validator.validateAccessToken("not-a-jwt")).isFalse();
        assertThat(validator.validateAccessToken(null)).isFalse();
        assertThat(validator.validateAccessToken("")).isFalse();
    }

    @Test
    @DisplayName("getUserId trả null cho token rác")
    void userIdNullForGarbage() {
        assertThat(validator.getUserId("xxx")).isNull();
    }
}
