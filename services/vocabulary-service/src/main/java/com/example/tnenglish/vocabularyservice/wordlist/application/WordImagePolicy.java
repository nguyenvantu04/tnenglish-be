package com.example.tnenglish.vocabularyservice.wordlist.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import java.net.URI;
import java.util.Locale;

/** Chỉ lưu URL, không fetch tài nguyên tùy ý từ server (tránh SSRF). */
public final class WordImagePolicy {
    private WordImagePolicy() { }
    public static String clean(String value) {
        if (value == null || value.isBlank()) return null;
        String url = value.strip();
        if (url.length() > 500 || url.contains("\\") || url.chars().anyMatch(Character::isISOControl)) invalid();
        if (url.matches("/vocabulary/wordlist-images/[a-f0-9-]{36}\\.png")) return url;
        // Chỉ cho phép sáu minh họa mẫu do ứng dụng sở hữu; không mở rộng sang đường dẫn tùy ý.
        if (url.matches("/wordlist/examples/(serendipity|resilient|eloquent|ephemeral|meticulous|ubiquitous)\\.webp")) return url;
        try {
            URI uri = URI.create(url);
            if (!"https".equalsIgnoreCase(uri.getScheme()) || uri.getUserInfo() != null
                    || uri.getHost() == null || uri.getPort() != -1) invalid();
            String host = uri.getHost().toLowerCase(Locale.ROOT);
            // Ảnh link bên ngoài không được trỏ vào localhost, mạng nội bộ hoặc địa chỉ IP.
            if (!host.contains(".") || host.equals("localhost") || host.endsWith(".localhost")
                    || host.endsWith(".local") || host.endsWith(".internal")
                    || host.matches("[0-9.]+") || host.contains(":")) invalid();
            return url;
        } catch (IllegalArgumentException ex) {
            throw new AppException(VocabularyErrorCode.MEDIA_PATH_REJECTED);
        }
    }
    private static void invalid() { throw new AppException(VocabularyErrorCode.MEDIA_PATH_REJECTED); }
}
