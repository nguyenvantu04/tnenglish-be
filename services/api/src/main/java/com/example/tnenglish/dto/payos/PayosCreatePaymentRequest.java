package com.example.tnenglish.dto.payos;

public record PayosCreatePaymentRequest(
        Long orderCode,
        Long amount,
        String description,
        String cancelUrl,
        String returnUrl,
        Long expiredAt,
        String signature
) {
}
