package com.example.tnenglish.aicore.core;

import java.net.URI;
import java.util.Locale;

/** Chuẩn hóa và kiểm tra URL của AI provider (chống SSRF: chỉ chấp nhận https:// hoặc localhost/127.0.0.1). */
public final class AiEndpointValidator {

    private AiEndpointValidator() {
    }

    public static String normalizeHttpsOrLocal(String rawBaseUrl) {
        if (rawBaseUrl == null || rawBaseUrl.isBlank()) {
            throw new AiProviderException(AiErrorCode.INVALID_URL, "Base URL không được để trống.");
        }
        String trimmed = rawBaseUrl.strip();
        if (trimmed.length() > 300 || trimmed.chars().anyMatch(Character::isISOControl)) {
            throw new AiProviderException(AiErrorCode.INVALID_URL, "Base URL quá dài hoặc chứa ký tự không hợp lệ.");
        }
        URI uri;
        try {
            uri = URI.create(trimmed);
        } catch (IllegalArgumentException ex) {
            throw new AiProviderException(AiErrorCode.INVALID_URL, "Base URL không đúng định dạng URI.", ex);
        }
        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
        String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
        boolean localHttp = "http".equals(scheme) && ("localhost".equals(host) || "127.0.0.1".equals(host));
        boolean trustedHttp = "http".equals(scheme) && trustedHttpOrigin(uri);
        if ((!"https".equals(scheme) && !localHttp && !trustedHttp)
                || host.isBlank()
                || uri.getUserInfo() != null
                || uri.getQuery() != null
                || uri.getFragment() != null) {
            throw new AiProviderException(AiErrorCode.INVALID_URL,
                    "Chỉ chấp nhận URL https:// (hoặc http://localhost / http://127.0.0.1 khi chạy local).");
        }
        String portPart = uri.getPort() > 0 ? ":" + uri.getPort() : "";
        String path = uri.getPath() == null ? "" : uri.getPath().replaceAll("/+$", "");
        return scheme + "://" + host + portPart + path;
    }

    // Deployment-only allowlist: an Admin cannot widen trust by entering another URL.
    private static boolean trustedHttpOrigin(URI uri) {
        String origin="http://"+uri.getHost()+":"+(uri.getPort()<0?80:uri.getPort());
        String trusted=System.getenv("TNENGLISH_AI_TRUSTED_HTTP_ORIGINS");
        if(trusted==null) return false;
        for(String item:trusted.split(",")) {
            try {
                URI allowed=URI.create(item.strip());
                if("http".equals(allowed.getScheme())&&allowed.getHost()!=null&&allowed.getUserInfo()==null
                        &&allowed.getQuery()==null&&allowed.getFragment()==null
                        &&(allowed.getPath()==null||allowed.getPath().isEmpty()||allowed.getPath().equals("/"))
                        &&origin.equalsIgnoreCase("http://"+allowed.getHost()+":"+(allowed.getPort()<0?80:allowed.getPort()))) return true;
            } catch(IllegalArgumentException ignored) {}
        }
        return false;
    }

    public static String normalizeSttBaseUrl(String raw) {
        String trimmed = raw == null ? "" : raw.trim();
        if (trimmed.isEmpty()) {
            throw new IllegalArgumentException("Base URL của provider STT không được để trống.");
        }
        if (trimmed.length() > 300 || trimmed.chars().anyMatch(Character::isISOControl)) {
            throw new IllegalArgumentException("Base URL quá dài hoặc chứa ký tự không hợp lệ.");
        }
        if (trimmed.endsWith("/audio/transcriptions")) {
            trimmed = trimmed.substring(0, trimmed.length() - "/audio/transcriptions".length());
        }
        while (trimmed.endsWith("/")) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        try {
            return normalizeHttpsOrLocal(trimmed);
        } catch (AiProviderException ex) {
            throw new IllegalArgumentException(ex.getMessage(), ex);
        }
    }

    public static URI resolveChatUri(String rawBaseUrl) {
        String normalized = normalizeHttpsOrLocal(rawBaseUrl);
        if (normalized.endsWith("/chat/completions")) {
            return URI.create(normalized);
        }
        return URI.create(normalized + "/chat/completions");
    }

    public static URI resolveModelsUri(String rawBaseUrl) {
        String normalized = normalizeHttpsOrLocal(rawBaseUrl);
        if (normalized.endsWith("/chat/completions")) {
            normalized = normalized.substring(0, normalized.length() - "/chat/completions".length());
        }
        if (normalized.endsWith("/models")) {
            return URI.create(normalized);
        }
        return URI.create(normalized + "/models");
    }

    public static boolean isLocalBaseUrl(String baseUrl) {
        if (baseUrl == null || baseUrl.isBlank()) {
            return false;
        }
        try {
            URI uri = URI.create(baseUrl.trim());
            String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
            return "localhost".equals(host) || "127.0.0.1".equals(host);
        } catch (Exception ignored) {
            return false;
        }
    }

    public static String hostOf(String url) {
        if (url == null || url.isBlank()) {
            return "";
        }
        try {
            return hostOf(URI.create(url.trim()));
        } catch (Exception ignored) {
            return "";
        }
    }

    public static String hostOf(URI uri) {
        if (uri == null || uri.getHost() == null) {
            return "";
        }
        return uri.getPort() > 0 ? uri.getHost() + ":" + uri.getPort() : uri.getHost();
    }

    public static String providerLabel(URI uri) {
        String host = (uri == null || uri.getHost() == null)
                ? "openai-compatible"
                : uri.getHost().toLowerCase(Locale.ROOT);
        if (host.contains("openrouter")) return "openrouter";
        if (host.contains("openai.com")) return "openai";
        if (host.contains("groq")) return "groq";
        if (host.contains("deepseek")) return "deepseek";
        if (host.contains("anthropic")) return "anthropic";
        if (host.contains("localhost") || host.equals("127.0.0.1")) return "openai-local";
        return host.length() > 32 ? host.substring(0, 32) : host;
    }

    public static String stripModelsPrefix(String model) {
        if (model == null) return "";
        String trimmed = model.strip();
        return trimmed.startsWith("models/") ? trimmed.substring("models/".length()) : trimmed;
    }
}
