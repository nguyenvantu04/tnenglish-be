package com.example.tnenglish.listening.config;

import com.example.tnenglish.common.security.SharedJwtValidator;
import com.example.tnenglish.common.websocket.JwtHandshakeInterceptor;
import org.springframework.context.ApplicationListener;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.SimpMessageHeaderAccessor;
import org.springframework.messaging.simp.SimpMessageType;
import org.springframework.messaging.simp.config.ChannelRegistration;
import org.springframework.messaging.simp.config.MessageBrokerRegistry;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.messaging.support.MessageHeaderAccessor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.config.annotation.EnableWebSocketMessageBroker;
import org.springframework.web.socket.config.annotation.StompEndpointRegistry;
import org.springframework.web.socket.config.annotation.WebSocketMessageBrokerConfigurer;
import org.springframework.web.socket.messaging.SessionDisconnectEvent;
import org.springframework.web.socket.server.HandshakeInterceptor;
import org.springframework.web.socket.server.support.DefaultHandshakeHandler;

import java.security.Principal;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** One broker, two original endpoint contracts, with endpoint-bound subscriptions and live account checks. */
@Configuration(proxyBeanMethods = false)
@EnableWebSocketMessageBroker
public class ListeningWebSocket implements WebSocketMessageBrokerConfigurer, ApplicationListener<SessionDisconnectEvent> {
    private static final String DESTINATION = ListeningWebSocket.class.getName() + ".destination";
    private final SharedJwtValidator validator;
    private final JwtHandshakeInterceptor authentication;
    private final Map<String, String> tokens = new ConcurrentHashMap<>();

    public ListeningWebSocket(JwtDecoder decoder) {
        validator = new SharedJwtValidator(decoder);
        authentication = new JwtHandshakeInterceptor(validator);
    }

    @Override public void registerStompEndpoints(StompEndpointRegistry registry) {
        endpoint(registry, "/ws", "/user/queue/video");
        endpoint(registry, "/ws-shadow", "/user/queue/shadowing");
    }

    private void endpoint(StompEndpointRegistry registry, String path, String destination) {
        registry.addEndpoint(path).addInterceptors(authentication, new HandshakeInterceptor() {
            @Override public boolean beforeHandshake(ServerHttpRequest request, ServerHttpResponse response,
                    WebSocketHandler handler, Map<String, Object> attributes) {
                attributes.put(DESTINATION, destination);
                return true;
            }
            @Override public void afterHandshake(ServerHttpRequest request, ServerHttpResponse response,
                    WebSocketHandler handler, Exception error) {}
        }).setHandshakeHandler(new DefaultHandshakeHandler() {
            @Override protected Principal determineUser(ServerHttpRequest request, WebSocketHandler handler,
                    Map<String, Object> attributes) {
                Object user = attributes.get(JwtHandshakeInterceptor.USER_ID_ATTRIBUTE);
                return user == null ? null : () -> user.toString();
            }
        }).setAllowedOriginPatterns("*");
    }

    @Override public void configureMessageBroker(MessageBrokerRegistry registry) {
        registry.enableSimpleBroker("/topic", "/queue");
        registry.setApplicationDestinationPrefixes("/app");
        registry.setUserDestinationPrefix("/user");
    }

    @Override public void configureClientInboundChannel(ChannelRegistration registration) {
        registration.interceptors(new ChannelInterceptor() {
            @Override public Message<?> preSend(Message<?> message, MessageChannel channel) {
                var access = MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);
                if (access == null || access.getCommand() == StompCommand.DISCONNECT) return message;
                Map<String, Object> attributes = access.getSessionAttributes();
                if (attributes == null) throw denied();
                String token = (String) attributes.get(JwtHandshakeInterceptor.ACCESS_TOKEN_ATTRIBUTE);
                if (access.getCommand() == StompCommand.CONNECT) {
                    String header = access.getFirstNativeHeader("Authorization");
                    String supplied = header != null && header.startsWith("Bearer ")
                            ? header.substring(7).trim() : access.getFirstNativeHeader("token");
                    if (supplied != null && !supplied.isBlank()) token = supplied;
                }
                if (!validator.validateAccessToken(token)) throw denied();
                String user = validator.getUserId(token);
                Object handshakeUser = attributes.get(JwtHandshakeInterceptor.USER_ID_ATTRIBUTE);
                if (user == null || !user.equals(handshakeUser)
                        || (access.getUser() != null && !user.equals(access.getUser().getName()))) throw denied();
                if (access.getCommand() == StompCommand.CONNECT) {
                    if (access.getSessionId() == null) throw denied();
                    attributes.put(JwtHandshakeInterceptor.ACCESS_TOKEN_ATTRIBUTE, token);
                    tokens.put(access.getSessionId(), token);
                    access.setUser(() -> user);
                }
                if (access.getCommand() == StompCommand.SUBSCRIBE
                        && !java.util.Objects.equals(attributes.get(DESTINATION), access.getDestination())) throw denied();
                // Notifications are server-only. Do not allow clients to publish to either module's queues/topics.
                if (access.getCommand() == StompCommand.SEND) throw denied();
                return message;
            }
        });
    }

    @Override public void configureClientOutboundChannel(ChannelRegistration registration) {
        registration.interceptors(new ChannelInterceptor() {
            @Override public Message<?> preSend(Message<?> message, MessageChannel channel) {
                var access = SimpMessageHeaderAccessor.wrap(message);
                if (access.getMessageType() != SimpMessageType.MESSAGE) return message;
                String token = access.getSessionId() == null ? null : tokens.get(access.getSessionId());
                return validator.validateAccessToken(token) ? message : null;
            }
        });
    }

    @Override public void onApplicationEvent(SessionDisconnectEvent event) { tokens.remove(event.getSessionId()); }
    private static AccessDeniedException denied() { return new AccessDeniedException("WebSocket account or endpoint authorization denied"); }
}
