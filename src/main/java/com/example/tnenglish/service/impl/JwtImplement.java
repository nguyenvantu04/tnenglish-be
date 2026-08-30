package com.example.tnenglish.service.impl;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.service.interfaces.JwtService;
import com.nimbusds.jose.*;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jose.crypto.MACVerifier;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.text.ParseException;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.UUID;

@Service
@Slf4j
public class JwtImplement implements JwtService {
    @Value("${jwt.secret-key}")
    private String secretKey;

    @Value("${jwt.expiration}")
    private long accessTokenExpiration;

    @Value("${jwt.refresh-expiration:604800000}")
    private long refreshTokenExpiration;
    @Override
    public String generateAccessToken(User user) {

        return generateToken(user,accessTokenExpiration,"access");
    }

    @Override
    public String generateRefreshToken(User user) {
        return generateToken(user,refreshTokenExpiration,"refresh");
    }

    @Override
    public boolean validateToken(String token) {
        if (!StringUtils.hasText(token)) {
            return false;
        }
        try {
            SignedJWT signedJWT = SignedJWT.parse(token);
            JWSVerifier verifier = new MACVerifier(secretKey.getBytes());
            boolean signatureValid = signedJWT.verify(verifier);
            JWTClaimsSet claimsSet = signedJWT.getJWTClaimsSet();
            Date expirationTime = claimsSet.getExpirationTime();
            boolean notExpired = expirationTime != null && expirationTime.after(new Date());
            return signatureValid && notExpired;
        } catch (JOSEException|ParseException e) {
            log.warn("Token không hợp lệ:{}",e.getMessage());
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
            JWSVerifier verifier = new MACVerifier(secretKey.getBytes());
            boolean signatureValid = signedJWT.verify(verifier);
            JWTClaimsSet claimsSet = signedJWT.getJWTClaimsSet();
            Date expirationTime = claimsSet.getExpirationTime();
            boolean notExpired = expirationTime != null && expirationTime.after(new Date());
            Object actualType = claimsSet.getClaim("tokenType");
            return signatureValid && notExpired && tokenType.equals(actualType);
        } catch (JOSEException|ParseException e) {
            log.warn("Token không hợp lệ:{}",e.getMessage());
            return false;
    }
    }

    @Override
    public String extractSubject(String token) {
        if (!StringUtils.hasText(token)) {
            throw new AppException(ErrorCode.INVALID_TOKEN);
        }
        try {
            SignedJWT signedJWT = SignedJWT.parse(token);
            String subject = signedJWT.getJWTClaimsSet().getSubject();
            if (!StringUtils.hasText(subject)) {
                throw new AppException(ErrorCode.INVALID_TOKEN);
            }
            return subject;
        }
        catch (ParseException e){
            throw new AppException(ErrorCode.INVALID_TOKEN);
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
    public String getUserId(String token    ) {
        if (!StringUtils.hasText(token)) {
            throw new AppException(ErrorCode.INVALID_TOKEN);
        }
        try {
            SignedJWT signedJWT = SignedJWT.parse(token);
            String userId = signedJWT.getJWTClaimsSet().getStringClaim("userId");
            if (!StringUtils.hasText(userId)) {
                throw new AppException(ErrorCode.INVALID_TOKEN);
            }
            return userId;
        }
        catch (ParseException e){
            throw new AppException(ErrorCode.INVALID_TOKEN);
        }
    }

    private String generateToken(User user, long expiration,String tokenType){
        JWSHeader header = new JWSHeader(JWSAlgorithm.HS512);
        JWTClaimsSet claimsSet = new JWTClaimsSet.Builder()
                .subject(user.getUserName())
                .claim("role",user.getRole().name())
                .claim("userId",user.getId())
                .claim(("tokenType"),tokenType)
                .issuer("tnenglish")
                .jwtID(UUID.randomUUID().toString())
                .issueTime(new Date())
                .expirationTime(new Date(
                        Instant.now().plus(expiration, ChronoUnit.MILLIS).toEpochMilli()
                ))
                .build();
        Payload payload = new Payload(claimsSet.toJSONObject());
        JWSObject jwsObject = new JWSObject(header,payload);
        try{
            jwsObject.sign(new MACSigner(secretKey.getBytes()));
            return jwsObject.serialize();
        }catch (JOSEException e){
            log.error("Không thể tạo JWT token:{}",e.getMessage());
            throw new RuntimeException("Không thể tạo token", e);
        }

    }
}
