package com.example.tnenglish.service.impl;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.AuthProvider;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.Role;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.oauth2.client.userinfo.DefaultOAuth2UserService;
import org.springframework.security.oauth2.client.userinfo.OAuth2UserRequest;
import org.springframework.security.oauth2.core.OAuth2AuthenticationException;
import org.springframework.security.oauth2.core.user.OAuth2User;
import org.springframework.stereotype.Service;

import java.util.Map;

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
        String email = extractEmail(provider, oAuth2User.getAttributes());
        String oauthId = extractOAuthId(provider, oAuth2User.getAttributes());
        String name = extractName(provider, oAuth2User.getAttributes());

        // Yêu cầu Google đã xác thực email — chặn ATO qua email claim chưa verify.
        Boolean emailVerifiedAttr = (Boolean) oAuth2User.getAttributes().get("email_verified");
        if (emailVerifiedAttr == null || !emailVerifiedAttr) {
            throw new AppException(ErrorCode.OAUTH2_EMAIL_NOT_VERIFIED);
        }

        // Ưu tiên lookup theo (oauthProvider, oauthId) — định danh Google ổn định,
        // không thể bị attacker chiếm bằng cách đổi email.
        User user = userRepository.findByOauthProviderAndOauthId(authProvider, oauthId)
                .orElseGet(() -> userRepository.findByEmailIgnoreCase(email)
                        .orElseGet(() -> createNewUser(email, name, oauthId, authProvider)));

        if (user.getDeactivatedAt() != null) {
            throw new AppException(ErrorCode.USER_DEACTIVATED);
        }

        if (user.getOauthProvider() == null) {
            // User tồn tại chưa gắn OAuth. Chỉ auto-link khi không có password (user "ma" —
            // không thể login LOCAL, an toàn để bind). Nếu có password thì phải qua flow
            // link thủ công để chứng minh quyền sở hữu email.
            if (user.getPasswordHash() != null) {
                throw new AppException(ErrorCode.OAUTH2_EMAIL_CONFLICT);
            }
            user.setOauthProvider(authProvider);
            user.setOauthId(oauthId);
            user.setEmailVerified(true);
            userRepository.save(user);
        } else if (!user.getOauthProvider().equals(authProvider) || !oauthId.equals(user.getOauthId())) {
            // Đã gắn provider khác hoặc oauthId khác — chặn overwrite để tránh ATO.
            throw new AppException(ErrorCode.OAUTH2_EMAIL_CONFLICT);
        }

        log.info("OAuth2 login success for email: {}", email);
        return oAuth2User;

    }
    private String extractEmail(String provider, Map<String,Object> attributes){
        return switch (provider.toLowerCase()){
            case "google"-> (String) attributes.get("email");
            default -> throw new AppException(ErrorCode.UNSUPPORTED_OAUTH2_PROVIDER);
        };
    }
    private String extractOAuthId(String provider, Map<String,Object> attributes){
        return switch (provider.toLowerCase()){
            case "google"-> (String) attributes.get("sub");
            default -> throw new AppException(ErrorCode.UNSUPPORTED_OAUTH2_PROVIDER);
        };
    }
    private String extractName(String provider, Map<String,Object> attributes){
        return switch (provider.toLowerCase()){
            case "google"-> (String) attributes.get("name");
            default -> throw new AppException(ErrorCode.UNSUPPORTED_OAUTH2_PROVIDER);
        };
    }
    private User createNewUser(String email, String name, String oauthId, AuthProvider provider) {

        User user = new User();

        user.setEmail(email);
        user.setUserName(name);
        user.setOauthId(oauthId);
        user.setOauthProvider(provider);
        user.setRole(Role.USER);
        user.setEmailVerified(true);

        return userRepository.save(user);
    }
}
