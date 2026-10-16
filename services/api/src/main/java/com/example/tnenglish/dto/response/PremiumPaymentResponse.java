package com.example.tnenglish.dto.response;

import java.time.Instant;

public record PremiumPaymentResponse(
        String paymentId,
        String txnRef,
        String packageType,
        Long amountVnd,
        String currency,
        String paymentUrl,
        Instant expiresAt
) {
}
