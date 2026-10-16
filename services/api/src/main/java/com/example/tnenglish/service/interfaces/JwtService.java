package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.entity.User;

public interface JwtService {
    String generateAccessToken(User user);
    String generateRefreshToken(User user);
    boolean validateToken(String token);
    boolean validateTokenType(String token,String tokenType);
    String extractSubject(String token);
    long getAccessTokenExpiration();
    long getRefreshTokenExpiration();
    String getUserId(String token);

}
