package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.service.JwtService;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.common.security.AccountAccessVerifier;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.JWSObject;
import com.nimbusds.jose.Payload;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jose.crypto.MACVerifier;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.text.ParseException;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.UUID;

/**
 * Cấp + verify JWT HS512 — bản chuyển từ api (giữ NGUYÊN format claims để token cấp
 * ở đây được mọi service hiện tại verify qua common mà không cần biết auth đã tách:
 * sub = userName, claims: role, userId, tokenType (access|refresh), iss = tnenglish.
 */
@Service
@Slf4j
@RequiredArgsConstructor
public class JwtImplement implements JwtService {
    private final AccountAccessVerifier accountAccessVerifier;

    @Value("${tnenglish.jwt.secret-key}")
    private String secretKey;

    @Value("${jwt.access-expiration-ms:86400000}")
    private long accessTokenExpiration;

    @Value("${jwt.refresh-expiration-ms:604800000}")
    private long refreshTokenExpiration;

    @Override
    public String generateAccessToken(User user) {
        return generateToken(user, accessTokenExpiration, "access");
    }

    @Override
    public String generateRefreshToken(User user) {
        return generateToken(user, refreshTokenExpiration, "refresh");
    }

    @Override
    public boolean validateToken(String token) {
        if (!StringUtils.hasText(token)) {
            return false;
        }
        try {
            SignedJWT signedJWT = SignedJWT.parse(token);
            boolean signatureValid = signedJWT.verify(new MACVerifier(secretKey.getBytes()));
            Date expirationTime = signedJWT.getJWTClaimsSet().getExpirationTime();
            return signatureValid && expirationTime != null && expirationTime.after(new Date());
        } catch (Exception e) {
            log.warn("Token không hợp lệ: {}", e.getMessage());
            return false;
        }
    }

    @Override
    public boolean validateTokenType(String token, String tokenType) {
        if (!StringUtils.hasText(token) || !StringUtils.hasText(tokenType)) {
            return false;
        }
        try {
            SignedJWT signedJWT = SignedJWT.parse(token);
            boolean signatureValid = signedJWT.verify(new MACVerifier(secretKey.getBytes()));
            Date expirationTime = signedJWT.getJWTClaimsSet().getExpirationTime();
            boolean notExpired = expirationTime != null && expirationTime.after(new Date());
            var claims = signedJWT.getJWTClaimsSet();
            if (!signatureValid || !notExpired || !tokenType.equals(claims.getClaim("tokenType"))) return false;
            var verified = org.springframework.security.oauth2.jwt.Jwt.withTokenValue(token)
                    .header("alg", "HS512").claims(values -> values.putAll(claims.getClaims()))
                    .expiresAt(expirationTime.toInstant());
            if (claims.getIssueTime() != null) verified.issuedAt(claims.getIssueTime().toInstant());
            // Refresh tokens issued concurrently with revocation cannot regain access later.
            accountAccessVerifier.verify(verified.build(), tokenType);
            return true;
        } catch (Exception e) {
            log.debug("Token không hợp lệ hoặc trạng thái tài khoản đã thay đổi");
            return false;
        }
    }

    @Override
    public String extractSubject(String token) {
        if (!StringUtils.hasText(token)) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
        try {
            String subject = SignedJWT.parse(token).getJWTClaimsSet().getSubject();
            if (!StringUtils.hasText(subject)) {
                throw new AppException(AuthErrorCode.INVALID_TOKEN);
            }
            return subject;
        } catch (ParseException e) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
    }

    @Override
    public long getAccessTokenExpiration() {
        return accessTokenExpiration;
    }

    @Override
    public long getRefreshTokenExpiration() {
        return refreshTokenExpiration;
    }

    @Override
    public String getUserId(String token) {
        if (!StringUtils.hasText(token)) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
        try {
            String userId = SignedJWT.parse(token).getJWTClaimsSet().getStringClaim("userId");
            if (!StringUtils.hasText(userId)) {
                throw new AppException(AuthErrorCode.INVALID_TOKEN);
            }
            return userId;
        } catch (ParseException e) {
            throw new AppException(AuthErrorCode.INVALID_TOKEN);
        }
    }

    private String generateToken(User user, long expiration, String tokenType) {
        JWSHeader header = new JWSHeader(JWSAlgorithm.HS512);
        JWTClaimsSet claimsSet = new JWTClaimsSet.Builder()
                .subject(user.getUserName())
                .claim("role", user.getRole().name())
                .claim("userId", user.getId())
                .claim("securityVersion", user.getSecurityVersion())
                .claim("tokenType", tokenType)
                .issuer("tnenglish")
                .jwtID(UUID.randomUUID().toString())
                .issueTime(new Date())
                .expirationTime(new Date(
                        Instant.now().plus(expiration, ChronoUnit.MILLIS).toEpochMilli()))
                .build();
        Payload payload = new Payload(claimsSet.toJSONObject());
        JWSObject jwsObject = new JWSObject(header, payload);
        try {
            jwsObject.sign(new MACSigner(secretKey.getBytes()));
            return jwsObject.serialize();
        } catch (Exception e) {
            log.error("Không thể tạo JWT token: {}", e.getMessage());
            throw new IllegalStateException("Không thể tạo token", e);
        }
    }
}
