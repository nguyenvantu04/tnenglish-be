package com.example.tnenglish.util;

import org.springframework.util.StringUtils;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Comparator;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Collectors;

public final class PayosSignatureUtil {
    private static final String HMAC_SHA256 = "HmacSHA256";

    private PayosSignatureUtil() {
    }

    public static String createPaymentLinkSignature(
            long amount,
            String cancelUrl,
            String description,
            long orderCode,
            String returnUrl,
            String checksumKey) {
        String data = "amount=" + amount
                + "&cancelUrl=" + cancelUrl
                + "&description=" + description
                + "&orderCode=" + orderCode
                + "&returnUrl=" + returnUrl;
        return hmacSha256(checksumKey, data);
    }

    public static boolean verifyWebhookSignature(Map<String, Object> data, String signature, String checksumKey) {
        if (data == null || !StringUtils.hasText(signature) || !StringUtils.hasText(checksumKey)) {
            return false;
        }
        String expected = hmacSha256(checksumKey, buildWebhookSignatureData(data));
        return MessageDigest.isEqual(
                expected.toLowerCase(Locale.ROOT).getBytes(StandardCharsets.UTF_8),
                signature.toLowerCase(Locale.ROOT).getBytes(StandardCharsets.UTF_8)
        );
    }

    public static String buildWebhookSignatureData(Map<String, Object> data) {
        return data.entrySet().stream()
                .filter(entry -> StringUtils.hasText(entry.getKey()))
                .sorted(Comparator.comparing(Map.Entry::getKey))
                .map(entry -> entry.getKey() + "=" + normalizeValue(entry.getValue()))
                .collect(Collectors.joining("&"));
    }

    public static String hmacSha256(String secretKey, String data) {
        try {
            Mac hmacSha256 = Mac.getInstance(HMAC_SHA256);
            SecretKeySpec secretKeySpec = new SecretKeySpec(
                    secretKey.getBytes(StandardCharsets.UTF_8), HMAC_SHA256);
            hmacSha256.init(secretKeySpec);
            byte[] bytes = hmacSha256.doFinal(data.getBytes(StandardCharsets.UTF_8));
            return toHex(bytes);
        } catch (Exception exception) {
            throw new IllegalStateException("Không thể tạo chữ ký PayOS", exception);
        }
    }

    private static String normalizeValue(Object value) {
        if (value == null) {
            return "";
        }
        String text = String.valueOf(value);
        if ("null".equalsIgnoreCase(text) || "undefined".equalsIgnoreCase(text)) {
            return "";
        }
        return text;
    }

    private static String toHex(byte[] bytes) {
        StringBuilder hash = new StringBuilder(bytes.length * 2);
        for (byte value : bytes) {
            hash.append(String.format("%02x", value));
        }
        return hash.toString();
    }
}
