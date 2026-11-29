package com.example.tnenglish.aicore.core;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

/** Rút gọn và làm sạch thông điệp lỗi từ phản hồi provider (không rò rỉ token/header). */
public final class AiErrorFormatter {

    private AiErrorFormatter() {
    }

    public static String extractProviderError(ObjectMapper mapper, String body) {
        if (body == null || body.isBlank()) return "";
        try {
            JsonNode node = mapper.readTree(body);
            String msg = node.path("error").path("message").asText("");
            if (msg.isBlank()) msg = node.path("message").asText("");
            if (msg.isBlank()) msg = node.path("detail").asText("");
            msg = msg.replaceAll("[\r\n]+", " ").strip();
            return msg.length() > 220 ? msg.substring(0, 220) + "…" : msg;
        } catch (Exception ignored) {
            String trimmed = body.replaceAll("[\r\n]+", " ").strip();
            return trimmed.length() > 160 ? trimmed.substring(0, 160) + "…" : trimmed;
        }
    }

    public static String extractProviderErrorWithStatus(ObjectMapper mapper, String body, int status) {
        String detail = extractProviderError(mapper, body);
        return detail.isBlank() ? ("Provider trả về HTTP " + status) : detail;
    }

    public static String abbreviate(String value, int max) {
        if (value == null) return "";
        String clean = value.replaceAll("\s+", " ").trim();
        return clean.length() > max ? clean.substring(0, max) + "…" : clean;
    }

    public static String safeMessage(Exception e, int max) {
        String msg = e.getMessage();
        return (msg == null || msg.isBlank()) ? e.getClass().getSimpleName() : abbreviate(msg, max);
    }
}
