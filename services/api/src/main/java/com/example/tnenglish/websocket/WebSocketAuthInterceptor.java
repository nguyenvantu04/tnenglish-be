package com.example.tnenglish.websocket;

import com.example.tnenglish.service.interfaces.JwtService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.jspecify.annotations.Nullable;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.http.server.ServletServerHttpRequest;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.server.HandshakeInterceptor;

import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

@Component
@RequiredArgsConstructor
@Slf4j
public class WebSocketAuthInterceptor implements HandshakeInterceptor {
    public static final String USER_ID_ATTRIBUTE = "userId";

    private final JwtService jwtService;

    @Override
    public boolean beforeHandshake(ServerHttpRequest request, ServerHttpResponse response, WebSocketHandler wsHandler,
            Map<String, Object> attributes) throws Exception {
        String token = extractToken(request);
        if (StringUtils.hasText(token) && jwtService.validateTokenType(token, "access")) {
            String userId = jwtService.getUserId(token);
            attributes.put(USER_ID_ATTRIBUTE, userId);
            log.info("WebSocket handshake thành công cho user: {}", userId);
            return true;
        }

        log.warn("WebSocket handshake bị từ chối: Token không hợp lệ hoặc thiếu token từ {}", request.getRemoteAddress());
        response.setStatusCode(HttpStatus.UNAUTHORIZED);
        return false;
    }

    private String extractToken(ServerHttpRequest request) {
        // 1. Query parameter từ servletRequest (nếu có)
        if (request instanceof ServletServerHttpRequest servletRequest) {
            String token = servletRequest.getServletRequest().getParameter("token");
            if (StringUtils.hasText(token)) {
                return token;
            }
        }

        // 2. Query parameter từ request URI (fallback cho reverse proxy / gateway)
        if (request.getURI() != null && StringUtils.hasText(request.getURI().getRawQuery())) {
            String[] params = request.getURI().getRawQuery().split("&");
            for (String param : params) {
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

        // 3. Header Authorization: Bearer <token>
        String authHeader = request.getHeaders().getFirst(HttpHeaders.AUTHORIZATION);
        if (StringUtils.hasText(authHeader) && authHeader.startsWith("Bearer ")) {
            return authHeader.substring(7).trim();
        }

        // 4. Cookie (access_token)
        List<String> cookieHeaders = request.getHeaders().get(HttpHeaders.COOKIE);
        if (cookieHeaders != null) {
            for (String cookieHeader : cookieHeaders) {
                for (String cookie : cookieHeader.split(";")) {
                    String[] pair = cookie.trim().split("=", 2);
                    if (pair.length == 2 && "access_token".equalsIgnoreCase(pair[0])) {
                        return pair[1].trim();
                    }
                }
            }
        }

        return null;
    }

    @Override
    public void afterHandshake(ServerHttpRequest request, ServerHttpResponse response, WebSocketHandler wsHandler,
            @Nullable Exception exception) {
    }
}
