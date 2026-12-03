package com.example.tnenglish.common.websocket;

import com.example.tnenglish.common.security.SharedJwtValidator;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.lang.Nullable;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.server.HandshakeInterceptor;

import java.util.Map;

/**
 * Handshake interceptor chuẩn: token hợp lệ → gắn userId vào attributes cho
 * DefaultHandshakeHandler.determineUser; thiếu/sai → từ chối 401.
 * Dùng chung cho mọi STOMP endpoint của các service.
 */
@RequiredArgsConstructor
@Slf4j
public class JwtHandshakeInterceptor implements HandshakeInterceptor {

    public static final String USER_ID_ATTRIBUTE = "userId";
    public static final String ACCESS_TOKEN_ATTRIBUTE = JwtHandshakeInterceptor.class.getName() + ".accessToken";

    private final SharedJwtValidator jwtValidator;

    @Override
    public boolean beforeHandshake(
            ServerHttpRequest request,
            ServerHttpResponse response,
            WebSocketHandler wsHandler,
            Map<String, Object> attributes) {
        String token = HandshakeTokenExtractor.extract(request);
        if (StringUtils.hasText(token) && jwtValidator.validateAccessToken(token)) {
            String userId = jwtValidator.getUserId(token);
            if (userId != null) {
                attributes.put(USER_ID_ATTRIBUTE, userId);
                attributes.put(ACCESS_TOKEN_ATTRIBUTE, token);
                return true;
            }
        }
        log.warn("Handshake WS bị từ chối: thiếu hoặc token không hợp lệ");
        response.setStatusCode(HttpStatus.UNAUTHORIZED);
        return false;
    }

    @Override
    public void afterHandshake(
            ServerHttpRequest request,
            ServerHttpResponse response,
            WebSocketHandler wsHandler,
            @Nullable Exception exception) {
    }
}
