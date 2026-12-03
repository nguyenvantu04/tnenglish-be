package com.example.tnenglish.dto.payos;

public record PayosWebhookResponse(
        String code,
        String desc,
        boolean success
) {
}
