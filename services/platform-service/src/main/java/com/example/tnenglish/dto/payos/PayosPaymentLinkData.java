package com.example.tnenglish.dto.payos;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

@JsonIgnoreProperties(ignoreUnknown = true)
public record PayosPaymentLinkData(
        Long orderCode,
        Long amount,
        String description,
        String paymentLinkId,
        String checkoutUrl,
        String qrCode,
        String status,
        String currency
) {
}
