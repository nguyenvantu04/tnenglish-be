package com.example.tnenglish.authservice.config;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Component;

/** Chỉ nhận hai authority cố định; không tin redirect query hoặc X-Forwarded-Host. */
@Component
public class OAuthEndpointPolicy {
    public boolean isPublicEndpoint(HttpServletRequest request) {
        String host = request.getHeader("Host");
        return "api.tnenglish.cyou".equalsIgnoreCase(host)
                || "api.tnenglish.cyou:443".equalsIgnoreCase(host);
    }

    public String callbackUrl(HttpServletRequest request) {
        requireOAuthHost(request);
        return (isPublicEndpoint(request) ? "https://api.tnenglish.cyou" : "http://localhost:8080")
                + "/login/oauth2/code/google";
    }

    public String frontendCallbackUrl(HttpServletRequest request) {
        requireOAuthHost(request);
        return (isPublicEndpoint(request) ? "https://tnenglish.cyou" : "http://localhost:4200")
                + "/auth/callback";
    }

    private void requireOAuthHost(HttpServletRequest request) {
        String host = request.getHeader("Host");
        if (!isPublicEndpoint(request) && !"localhost:8080".equalsIgnoreCase(host)
                && !"127.0.0.1:8080".equalsIgnoreCase(host)) {
            throw new IllegalArgumentException("Unsupported OAuth host");
        }
    }
}
