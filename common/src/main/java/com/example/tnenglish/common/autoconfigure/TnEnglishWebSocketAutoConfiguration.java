package com.example.tnenglish.common.autoconfigure;

import com.example.tnenglish.common.config.TnEnglishJwtProperties;
import com.example.tnenglish.common.config.TnEnglishWebSocketProperties;
import com.example.tnenglish.common.security.SharedJwtValidator;
import com.example.tnenglish.common.websocket.JwtHandshakeInterceptor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.boot.autoconfigure.condition.ConditionalOnClass;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.ApplicationListener;
import org.springframework.web.socket.messaging.SessionDisconnectEvent;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.messaging.simp.config.ChannelRegistration;
import org.springframework.messaging.simp.config.MessageBrokerRegistry;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.SimpMessageType;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.messaging.support.MessageHeaderAccessor;
import org.springframework.util.StringUtils;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.config.annotation.EnableWebSocketMessageBroker;
import org.springframework.web.socket.config.annotation.StompEndpointRegistry;
import org.springframework.web.socket.config.annotation.WebSocketMessageBrokerConfigurer;
import org.springframework.web.socket.server.support.DefaultHandshakeHandler;

import java.security.Principal;
import java.util.Map;

/**
 * STOMP broker CHUẨN cho mọi service: endpoint cấu hình được
 * ({@code tnenglish.websocket.endpoint}), xác thực JWT ở handshake
 * (query token/Authorization) VÀ ở STOMP CONNECT, user prefix /user.
 *
 * <p>Service chỉ cần yaml:
 * <pre>
 * tnenglish:
 *   websocket:
 *     enabled: true
 *     endpoint: /ws-shadow
 * </pre>
 * Service push notification qua {@code SimpMessagingTemplate.convertAndSendToUser(userId, "/queue/...", payload)}.
 */
@AutoConfiguration
@ConditionalOnClass(SimpMessagingTemplate.class)
@ConditionalOnProperty(prefix = "tnenglish.websocket", name = "enabled", havingValue = "true")
@EnableConfigurationProperties({TnEnglishJwtProperties.class, TnEnglishWebSocketProperties.class})
@EnableWebSocketMessageBroker
@Slf4j
public class TnEnglishWebSocketAutoConfiguration {

    @Bean
    @ConditionalOnMissingBean
    SharedJwtValidator sharedJwtValidator(JwtDecoder decoder) {
        return new SharedJwtValidator(decoder);
    }

    @Bean
    @ConditionalOnMissingBean
    JwtHandshakeInterceptor jwtHandshakeInterceptor(SharedJwtValidator jwtValidator) {
        return new JwtHandshakeInterceptor(jwtValidator);
    }

    @Bean
    TnEnglishStompConfigurer tnEnglishStompConfigurer(
            TnEnglishWebSocketProperties properties,
            JwtHandshakeInterceptor handshakeInterceptor,
            SharedJwtValidator jwtValidator) {
        return new TnEnglishStompConfigurer(properties, handshakeInterceptor, jwtValidator);
    }

    /**
     * Configurer thật — đăng ký endpoint + broker + xác thực CONNECT.
     * Package-private static để giữ mọi chi tiết trong thư viện.
     */
    static class TnEnglishStompConfigurer implements WebSocketMessageBrokerConfigurer,
            ApplicationListener<SessionDisconnectEvent> {

        private final TnEnglishWebSocketProperties properties;
        private final JwtHandshakeInterceptor handshakeInterceptor;
        private final SharedJwtValidator jwtValidator;
        private final Map<String, String> sessionTokens = new ConcurrentHashMap<>();

        @Override
        public void onApplicationEvent(SessionDisconnectEvent event) {
            sessionTokens.remove(event.getSessionId());
        }

        TnEnglishStompConfigurer(
                TnEnglishWebSocketProperties properties,
                JwtHandshakeInterceptor handshakeInterceptor,
                SharedJwtValidator jwtValidator) {
            this.properties = properties;
            this.handshakeInterceptor = handshakeInterceptor;
            this.jwtValidator = jwtValidator;
        }

        @Override
        public void registerStompEndpoints(StompEndpointRegistry registry) {
            registry.addEndpoint(properties.getEndpoint())
                    .addInterceptors(handshakeInterceptor)
                    .setHandshakeHandler(new DefaultHandshakeHandler() {
                        @Override
                        protected Principal determineUser(
                                org.springframework.http.server.ServerHttpRequest request,
                                WebSocketHandler wsHandler,
                                Map<String, Object> attributes) {
                            Object userId = attributes.get(JwtHandshakeInterceptor.USER_ID_ATTRIBUTE);
                            return userId == null ? null : () -> userId.toString();
                        }
                    })
                    .setAllowedOriginPatterns("*");
        }

        @Override
        public void configureMessageBroker(MessageBrokerRegistry config) {
            config.enableSimpleBroker("/topic", "/queue");
            config.setApplicationDestinationPrefixes("/app");
            config.setUserDestinationPrefix("/user");
        }

        @Override
        public void configureClientInboundChannel(ChannelRegistration registration) {
            registration.interceptors(new ChannelInterceptor() {
                @Override
                public Message<?> preSend(Message<?> message, MessageChannel channel) {
                    StompHeaderAccessor accessor =
                            MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);
                    if (accessor == null || StompCommand.DISCONNECT.equals(accessor.getCommand())) return message;
                    Map<String, Object> attributes = accessor.getSessionAttributes();
                    String token = attributes == null ? null
                            : (String) attributes.get(JwtHandshakeInterceptor.ACCESS_TOKEN_ATTRIBUTE);
                    if (StompCommand.CONNECT.equals(accessor.getCommand())) {
                        String authorization = accessor.getFirstNativeHeader("Authorization");
                        String supplied = StringUtils.hasText(authorization) && authorization.startsWith("Bearer ")
                                ? authorization.substring(7).trim() : accessor.getFirstNativeHeader("token");
                        if (StringUtils.hasText(supplied)) token = supplied;
                    }
                    if (!jwtValidator.validateAccessToken(token)) {
                        throw new AccessDeniedException("WebSocket account authorization expired or changed");
                    }
                    String userId = jwtValidator.getUserId(token);
                    if (userId == null || (accessor.getUser() != null && !userId.equals(accessor.getUser().getName()))) {
                        throw new AccessDeniedException("WebSocket identity mismatch");
                    }
                    if (StompCommand.CONNECT.equals(accessor.getCommand())) {
                        if (attributes == null) throw new AccessDeniedException("WebSocket session unavailable");
                        attributes.put(JwtHandshakeInterceptor.ACCESS_TOKEN_ATTRIBUTE, token);
                        if (accessor.getSessionId() == null) throw new AccessDeniedException("WebSocket session unavailable");
                        sessionTokens.put(accessor.getSessionId(), token);
                        accessor.setUser(() -> userId);
                    }
                    return message;
                }
            });
        }

        @Override
        public void configureClientOutboundChannel(ChannelRegistration registration) {
            registration.interceptors(new ChannelInterceptor() {
                @Override
                public Message<?> preSend(Message<?> message, MessageChannel channel) {
                    var accessor = org.springframework.messaging.simp.SimpMessageHeaderAccessor.wrap(message);
                    if (accessor.getMessageType() != SimpMessageType.MESSAGE) return message;
                    String sessionId = accessor.getSessionId();
                    String token = sessionId == null ? null : sessionTokens.get(sessionId);
                    // Broker-generated messages need not carry session attributes; use the CONNECT binding.
                    // Re-check server pushes too: an existing subscription must not outlive account access.
                    return jwtValidator.validateAccessToken(token) ? message : null;
                }
            });
        }
    }
}
