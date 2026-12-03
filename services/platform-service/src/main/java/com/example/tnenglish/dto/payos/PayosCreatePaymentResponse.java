package com.example.tnenglish.dto.payos;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

@JsonIgnoreProperties(ignoreUnknown = true)
public record PayosCreatePaymentResponse(
        String code,
        String desc,
        PayosPaymentLinkData data
) {
}
