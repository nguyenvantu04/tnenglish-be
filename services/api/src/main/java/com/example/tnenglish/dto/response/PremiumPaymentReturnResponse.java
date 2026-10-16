package com.example.tnenglish.dto.response;

public record PremiumPaymentReturnResponse(
        String txnRef,
        Long orderCode,
        boolean verified,
        boolean paymentSuccess,
        String providerCode,
        String providerStatus,
        String paymentStatus,
        String message
) {
}
