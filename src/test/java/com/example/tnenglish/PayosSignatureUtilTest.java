package com.example.tnenglish;

import com.example.tnenglish.util.PayosSignatureUtil;
import org.junit.jupiter.api.Test;

import java.util.LinkedHashMap;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

class PayosSignatureUtilTest {
    private static final String SECRET = "payos-checksum-secret";

    @Test
    void createPaymentLinkSignatureUsesPayosCanonicalString() {
        String canonical = "amount=50000&cancelUrl=http://localhost:4200/premium/cancel&description=PREMIUM 123456&orderCode=123456&returnUrl=http://localhost:4200/premium/return";
        String expected = PayosSignatureUtil.hmacSha256(SECRET, canonical);

        String actual = PayosSignatureUtil.createPaymentLinkSignature(
                50_000L,
                "http://localhost:4200/premium/cancel",
                "PREMIUM 123456",
                123456L,
                "http://localhost:4200/premium/return",
                SECRET
        );

        assertThat(actual).isEqualTo(expected);
    }

    @Test
    void verifyWebhookSignatureSortsFieldsAlphabetically() {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("reference", "TF230204212323");
        data.put("amount", 50_000L);
        data.put("orderCode", 123456L);
        data.put("currency", "VND");
        data.put("code", "00");
        String signature = PayosSignatureUtil.hmacSha256(SECRET, PayosSignatureUtil.buildWebhookSignatureData(data));

        assertThat(PayosSignatureUtil.verifyWebhookSignature(data, signature, SECRET)).isTrue();
    }

    @Test
    void verifyWebhookSignatureTreatsNullAsEmpty() {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("amount", 50_000L);
        data.put("description", null);
        data.put("orderCode", 123456L);
        String signature = PayosSignatureUtil.hmacSha256(SECRET, "amount=50000&description=&orderCode=123456");

        assertThat(PayosSignatureUtil.verifyWebhookSignature(data, signature, SECRET)).isTrue();
    }

    @Test
    void verifyWebhookSignatureRejectsTampering() {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("amount", 50_000L);
        data.put("orderCode", 123456L);
        String signature = PayosSignatureUtil.hmacSha256(SECRET, PayosSignatureUtil.buildWebhookSignatureData(data));
        data.put("amount", 999_000L);

        assertThat(PayosSignatureUtil.verifyWebhookSignature(data, signature, SECRET)).isFalse();
    }
}
