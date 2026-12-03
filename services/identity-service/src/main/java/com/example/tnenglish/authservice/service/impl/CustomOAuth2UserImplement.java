package com.example.tnenglish.authservice.service.impl;

import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.enums.AuthProvider;
import com.example.tnenglish.authservice.enums.Role;
import com.example.tnenglish.authservice.exception.AuthErrorCode;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.common.exception.AppException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.oauth2.client.userinfo.DefaultOAuth2UserService;
import org.springframework.security.oauth2.client.userinfo.OAuth2UserRequest;
import org.springframework.security.oauth2.core.OAuth2AuthenticationException;
import org.springframework.security.oauth2.core.user.OAuth2User;
import org.springframework.stereotype.Service;

import java.util.Map;

/** Mapping user Google — chuyển nguyên logic anti-ATO từ api (lookup theo oauthId trước). */
@Service
@RequiredArgsConstructor
@Slf4j
public class CustomOAuth2UserImplement extends DefaultOAuth2UserService {
    private final UserRepository userRepository;

    @Override
    public OAuth2User loadUser(OAuth2UserRequest userRequest) throws OAuth2AuthenticationException {
        OAuth2User oAuth2User = super.loadUser(userRequest);

        String provider = userRequest.getClientRegistration().getRegistrationId();
        AuthProvider authProvider = AuthProvider.valueOf(provider.toUpperCase());
        String email = extractAttr(provider, oAuth2User.getAttributes(), "email");
        String oauthId = extractAttr(provider, oAuth2User.getAttributes(), "sub");

        // Yêu cầu Google đã xác thực email — chặn ATO qua email claim chưa verify.
        Boolean emailVerifiedAttr = (Boolean) oAuth2User.getAttributes().get("email_verified");
        if (emailVerifiedAttr == null || !emailVerifiedAttr) {
            throw new AppException(AuthErrorCode.OAUTH2_EMAIL_NOT_VERIFIED);
        }

        User user = userRepository.findByOauthProviderAndOauthId(authProvider, oauthId)
                .orElseGet(() -> userRepository.findByEmailIgnoreCase(email)
                        .orElseGet(() -> createNewUser(email, oauthId, authProvider)));

        if (user.getDeactivatedAt() != null) {
            throw new AppException(AuthErrorCode.USER_DEACTIVATED);
        }

        if (user.getOauthProvider() == null) {
            if (user.getPasswordHash() != null) {
                throw new AppException(AuthErrorCode.OAUTH2_EMAIL_CONFLICT);
            }
            if (userRepository.linkOAuthIfActive(user.getId(), authProvider, oauthId) != 1) {
                throw new AppException(AuthErrorCode.OAUTH2_EMAIL_CONFLICT);
            }
        } else if (!user.getOauthProvider().equals(authProvider) || !oauthId.equals(user.getOauthId())) {
            throw new AppException(AuthErrorCode.OAUTH2_EMAIL_CONFLICT);
        }

        log.info("OAuth2 login success for email: {}", email);
        return oAuth2User;
    }

    private String extractAttr(String provider, Map<String, Object> attributes, String key) {
        return switch (provider.toLowerCase()) {
            case "google" -> (String) attributes.get(key);
            default -> throw new AppException(AuthErrorCode.UNSUPPORTED_OAUTH2_PROVIDER);
        };
    }

    private User createNewUser(String email, String oauthId, AuthProvider provider) {
        return userRepository.save(User.builder()
                .email(email)
                // Định danh JWT ổn định và duy nhất; tên người dùng chọn ở welcome.
                .userName("oauth-" + java.util.UUID.randomUUID())
                .oauthId(oauthId)
                .oauthProvider(provider)
                .role(Role.USER)
                .emailVerified(true)
                .build());
    }
}
