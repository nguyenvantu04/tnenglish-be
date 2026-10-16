package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.payos.PayosWebhookRequest;
import com.example.tnenglish.dto.payos.PayosWebhookResponse;
import com.example.tnenglish.dto.request.PremiumRegisterRequest;
import com.example.tnenglish.dto.response.PremiumPaymentResponse;
import com.example.tnenglish.dto.response.PremiumPaymentReturnResponse;

import java.util.Map;

public interface PremiumService {
    PremiumPaymentResponse registerPremium(PremiumRegisterRequest request, String ipAddress);

    PremiumPaymentReturnResponse handlePayosReturn(Map<String, String> params);

    PayosWebhookResponse handlePayosWebhook(PayosWebhookRequest request);
}
