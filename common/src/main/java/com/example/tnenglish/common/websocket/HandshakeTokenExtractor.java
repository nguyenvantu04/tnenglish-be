package com.example.tnenglish.common.websocket;

import org.springframework.http.HttpHeaders;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.util.StringUtils;

import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;

/** Trích token JWT từ handshake WS: query param ?token=... hoặc header Authorization. */
public final class HandshakeTokenExtractor {

    private HandshakeTokenExtractor() {
    }

    public static String extract(ServerHttpRequest request) {
        // 1. Servlet parameter (kiểu FE đang dùng: /ws-xxx?token=...).
        if (request instanceof org.springframework.http.server.ServletServerHttpRequest servletRequest) {
            String token = servletRequest.getServletRequest().getParameter("token");
            if (StringUtils.hasText(token)) {
                return token;
            }
        }
        // 2. Query param từ URI (fallback cho reverse proxy / gateway ghép lại URI).
        if (request.getURI() != null && StringUtils.hasText(request.getURI().getRawQuery())) {
            for (String param : request.getURI().getRawQuery().split("&")) {
                String[] pair = param.split("=", 2);
                if (pair.length == 2 && "token".equalsIgnoreCase(pair[0])) {
                    try {
                        return URLDecoder.decode(pair[1], StandardCharsets.UTF_8);
                    } catch (Exception ignored) {
                        return pair[1];
                    }
                }
            }
        }
        // 3. Header Authorization: Bearer <token>.
        String authHeader = request.getHeaders().getFirst(HttpHeaders.AUTHORIZATION);
        if (StringUtils.hasText(authHeader) && authHeader.startsWith("Bearer ")) {
            return authHeader.substring(7).trim();
        }
        return null;
    }
}
