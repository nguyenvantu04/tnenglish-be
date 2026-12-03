package com.example.tnenglish.dto.payos;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

import java.util.Map;

@JsonIgnoreProperties(ignoreUnknown = true)
public record PayosWebhookRequest(
        String code,
        String desc,
        Boolean success,
        Map<String, Object> data,
        String signature
) {
}
