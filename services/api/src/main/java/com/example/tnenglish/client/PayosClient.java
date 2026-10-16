package com.example.tnenglish.client;

import com.example.tnenglish.config.PayosProperties;
import com.example.tnenglish.dto.payos.PayosCreatePaymentRequest;
import com.example.tnenglish.dto.payos.PayosCreatePaymentResponse;
import com.example.tnenglish.dto.payos.PayosPaymentLinkData;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.util.PayosSignatureUtil;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.time.Duration;
import java.time.Instant;

@Service
@RequiredArgsConstructor
@Slf4j
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class PayosClient {
    private static final String CREATE_PAYMENT_PATH = "/v2/payment-requests";
    private static final String SUCCESS_CODE = "00";

    PayosProperties payosProperties;
    RestClient.Builder restClientBuilder;

    public PayosPaymentLinkData createPaymentLink(
            Long orderCode,
            Long amountVnd,
            String description,
            Instant expiresAt) {
        String signature = PayosSignatureUtil.createPaymentLinkSignature(
                amountVnd,
                payosProperties.getCancelUrl(),
                description,
                orderCode,
                payosProperties.getReturnUrl(),
                payosProperties.getChecksumKey()
        );

        PayosCreatePaymentRequest request = new PayosCreatePaymentRequest(
                orderCode,
                amountVnd,
                description,
                payosProperties.getCancelUrl(),
                payosProperties.getReturnUrl(),
                expiresAt != null ? expiresAt.getEpochSecond() : null,
                signature
        );

        try {
            PayosCreatePaymentResponse response = restClientBuilder
                    .requestFactory(requestFactory())
                    .baseUrl(normalizeBaseUrl(payosProperties.getBaseUrl()))
                    .build()
                    .post()
                    .uri(CREATE_PAYMENT_PATH)
                    .contentType(MediaType.APPLICATION_JSON)
                    .header("x-client-id", payosProperties.getClientId())
                    .header("x-api-key", payosProperties.getApiKey())
                    .body(request)
                    .retrieve()
                    .body(PayosCreatePaymentResponse.class);
            return validateCreatePaymentResponse(orderCode, response);
        } catch (RestClientException exception) {
            log.error("Không thể tạo payment link PayOS. orderCode={}", orderCode, exception);
            throw new AppException(ErrorCode.PREMIUM_PAYMENT_CREATE_FAILED);
        }
    }

    private PayosPaymentLinkData validateCreatePaymentResponse(
            Long requestedOrderCode,
            PayosCreatePaymentResponse response) {
        if (response == null || response.data() == null || !StringUtils.hasText(response.data().checkoutUrl())) {
            log.warn("PayOS create payment response thiếu checkoutUrl. orderCode={}, response={}", requestedOrderCode, response);
            throw new AppException(ErrorCode.PREMIUM_PAYMENT_CREATE_FAILED);
        }
        if (StringUtils.hasText(response.code()) && !SUCCESS_CODE.equals(response.code())) {
            log.warn("PayOS create payment thất bại. orderCode={}, code={}, desc={}", requestedOrderCode, response.code(), response.desc());
            throw new AppException(ErrorCode.PREMIUM_PAYMENT_CREATE_FAILED);
        }
        if (response.data().orderCode() != null && !requestedOrderCode.equals(response.data().orderCode())) {
            log.warn("PayOS trả orderCode không khớp. requested={}, actual={}", requestedOrderCode, response.data().orderCode());
            throw new AppException(ErrorCode.PREMIUM_PAYMENT_CREATE_FAILED);
        }
        return response.data();
    }

    private SimpleClientHttpRequestFactory requestFactory() {
        SimpleClientHttpRequestFactory requestFactory = new SimpleClientHttpRequestFactory();
        requestFactory.setConnectTimeout(Duration.ofSeconds(10));
        requestFactory.setReadTimeout(Duration.ofSeconds(20));
        return requestFactory;
    }

    private String normalizeBaseUrl(String baseUrl) {
        if (!StringUtils.hasText(baseUrl)) {
            return "https://api-merchant.payos.vn";
        }
        return baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
    }
}
