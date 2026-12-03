package com.example.tnenglish.authservice.config;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.security.oauth2.client.registration.ClientRegistrationRepository;
import org.springframework.security.oauth2.client.web.DefaultOAuth2AuthorizationRequestResolver;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizationRequestResolver;
import org.springframework.security.oauth2.core.endpoint.OAuth2AuthorizationRequest;
import org.springframework.stereotype.Component;

/** Giữ state/nonce/PKCE mặc định của Spring, chỉ chọn callback từ allowlist. */
@Component
public class LocalAndPublicOAuthRequestResolver implements OAuth2AuthorizationRequestResolver {
    private final DefaultOAuth2AuthorizationRequestResolver delegate;
    private final OAuthEndpointPolicy endpoints;

    public LocalAndPublicOAuthRequestResolver(ClientRegistrationRepository registrations,
            OAuthEndpointPolicy endpoints) {
        this.delegate = new DefaultOAuth2AuthorizationRequestResolver(registrations, "/oauth2/authorization");
        this.endpoints = endpoints;
    }

    @Override
    public OAuth2AuthorizationRequest resolve(HttpServletRequest request) {
        return withCallback(request, delegate.resolve(request));
    }

    @Override
    public OAuth2AuthorizationRequest resolve(HttpServletRequest request, String registrationId) {
        return withCallback(request, delegate.resolve(request, registrationId));
    }

    private OAuth2AuthorizationRequest withCallback(HttpServletRequest request,
            OAuth2AuthorizationRequest authorization) {
        return authorization == null ? null : OAuth2AuthorizationRequest.from(authorization)
                .redirectUri(endpoints.callbackUrl(request)).build();
    }
}
