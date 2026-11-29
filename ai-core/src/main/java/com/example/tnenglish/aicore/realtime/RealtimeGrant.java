package com.example.tnenglish.aicore.realtime;

import java.time.Instant;
import java.util.Map;

/** Phiên kết nối realtime đã được cấp quyền (token tạm + endpoint + setup map). */
public record RealtimeGrant(
        String token,
        String endpoint,
        String model,
        Instant expiresAt,
        Map<String, Object> setup
) {
}
