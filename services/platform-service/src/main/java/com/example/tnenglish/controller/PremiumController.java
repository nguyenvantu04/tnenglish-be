package com.example.tnenglish.controller;

import com.example.tnenglish.dto.payos.PayosWebhookRequest;
import com.example.tnenglish.dto.payos.PayosWebhookResponse;
import com.example.tnenglish.dto.request.PremiumRegisterRequest;
import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.PremiumPaymentResponse;
import com.example.tnenglish.dto.response.PremiumPaymentReturnResponse;
import com.example.tnenglish.service.interfaces.PremiumService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@Slf4j
@RestController
@RequestMapping("/premium")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class PremiumController {

    PremiumService premiumService;

    @PostMapping("/register")
    public ResponseEntity<ApiResponse<PremiumPaymentResponse>> registerPremium(
            @RequestBody @Valid PremiumRegisterRequest request,
            HttpServletRequest httpRequest) {
        PremiumPaymentResponse data = premiumService.registerPremium(request, resolveClientIp(httpRequest));
        return ResponseEntity.ok(ApiResponse.success("Tạo thanh toán Premium thành công", data));
    }

    @GetMapping("/payos/return")
    public ResponseEntity<ApiResponse<PremiumPaymentReturnResponse>> handlePayosReturn(
            @RequestParam Map<String, String> params) {
        PremiumPaymentReturnResponse data = premiumService.handlePayosReturn(params);
        return ResponseEntity.ok(ApiResponse.success("Nhận kết quả thanh toán PayOS thành công", data));
    }

    @PostMapping("/payos/webhook")
    public ResponseEntity<PayosWebhookResponse> handlePayosWebhook(@RequestBody PayosWebhookRequest request) {
        try {
            return ResponseEntity.ok(premiumService.handlePayosWebhook(request));
        } catch (Exception exception) {
            log.error("Không thể xử lý webhook PayOS", exception);
            return ResponseEntity.ok(new PayosWebhookResponse("99", "Unknown error", false));
        }
    }

    private String resolveClientIp(HttpServletRequest request) {
        String forwardedFor = request.getHeader("X-Forwarded-For");
        if (StringUtils.hasText(forwardedFor)) {
            String ip = forwardedFor.split(",")[0].trim();
            return normalizeLocalIp(ip);
        }
        String realIp = request.getHeader("X-Real-IP");
        if (StringUtils.hasText(realIp)) {
            return normalizeLocalIp(realIp);
        }
        return normalizeLocalIp(request.getRemoteAddr());
    }

    private String normalizeLocalIp(String ip) {
        if (ip == null) return "127.0.0.1";
        if ("0:0:0:0:0:0:0:1".equals(ip) || "::1".equals(ip) || "0%3A0%3A0%3A0%3A0%3A0%3A0%3A1".equals(ip)) {
            return "127.0.0.1";
        }
        return ip;
    }
}
