package com.example.tnenglish.service.impl;

import com.example.tnenglish.client.PayosClient;
import com.example.tnenglish.config.PayosProperties;
import com.example.tnenglish.config.PremiumPackageProperties;
import com.example.tnenglish.dto.payos.PayosPaymentLinkData;
import com.example.tnenglish.dto.payos.PayosWebhookRequest;
import com.example.tnenglish.dto.payos.PayosWebhookResponse;
import com.example.tnenglish.dto.request.PremiumRegisterRequest;
import com.example.tnenglish.dto.response.PremiumPaymentResponse;
import com.example.tnenglish.dto.response.PremiumPaymentReturnResponse;
import com.example.tnenglish.entity.PremiumPayment;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.PremiumPaymentStatus;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.repository.PremiumPaymentRepository;
import com.example.tnenglish.service.interfaces.PremiumService;
import com.example.tnenglish.util.CurrentUserProvider;
import com.example.tnenglish.util.PayosSignatureUtil;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;

@Service
@RequiredArgsConstructor
@Slf4j
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class PremiumImplement implements PremiumService {
    private static final String PROVIDER_PAYOS = "PAYOS";
    private static final String CURRENCY = "VND";
    private static final String SUCCESS_CODE = "00";
    private static final ZoneId VIETNAM_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final DateTimeFormatter TXN_REF_DATE_FORMATTER = DateTimeFormatter.ofPattern("yyyyMMddHHmmss");
    private static final DateTimeFormatter PAYOS_TRANSACTION_DATE_FORMATTER = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss");

    CurrentUserProvider currentUserProvider;
    PremiumPaymentRepository premiumPaymentRepository;
    PremiumPackageProperties premiumPackageProperties;
    com.example.tnenglish.client.AuthApiClient authApiClient;
    PayosProperties payosProperties;
    PayosClient payosClient;
    @lombok.experimental.NonFinal
    com.example.tnenglish.service.PlanCatalogService planCatalog;

    @org.springframework.beans.factory.annotation.Autowired
    void catalog(com.example.tnenglish.service.PlanCatalogService catalog) { this.planCatalog = catalog; }

    @Override
    @Transactional
    public PremiumPaymentResponse registerPremium(PremiumRegisterRequest request, String ipAddress) {
        validatePayosConfig();

        String userId = currentUserProvider.getCurrentUserId();
        var catalog = planCatalog.catalog();
        if (!catalog.version().equals(request.catalogVersion()))
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT, "PLAN_CATALOG_CHANGED");
        long amountVnd = catalog.offers().stream().filter(offer -> offer.packageType().equals(request.packageType().name()))
                .findFirst().orElseThrow().amountVnd();
        if (amountVnd <= 0) {
            throw new AppException(ErrorCode.PREMIUM_PACKAGE_PRICE_INVALID);
        }

        Instant now = Instant.now();
        Instant expiresAt = now.plusSeconds((long) payosProperties.getPaymentExpireMinutes() * 60);
        PremiumPayment payment = createPendingPayment(userId, request, amountVnd, expiresAt);
        payment.setCatalogVersion(catalog.version());
        payment.setEntitlementSnapshot(planCatalog.snapshot(catalog));

        PayosPaymentLinkData paymentLink = payosClient.createPaymentLink(
                payment.getOrderCode(),
                payment.getAmountVnd(),
                buildPayosDescription(payment.getOrderCode()),
                payment.getExpiresAt()
        );
        payment.setProviderPaymentLinkId(paymentLink.paymentLinkId());
        payment.setProviderStatus(paymentLink.status());
        premiumPaymentRepository.save(payment);

        return new PremiumPaymentResponse(
                payment.getId(),
                payment.getTxnRef(),
                payment.getPackageType().name(),
                payment.getAmountVnd(),
                CURRENCY,
                paymentLink.checkoutUrl(),
                payment.getExpiresAt()
        );
    }

    @Override
    @Transactional(readOnly = true)
    public PremiumPaymentReturnResponse handlePayosReturn(Map<String, String> params) {
        Long orderCode = extractOrderCodeFromParams(params);
        String providerCode = firstText(params, "code");
        boolean cancelled = isCancelledReturn(params);
        String providerStatus = cancelled ? "CANCELLED" : firstText(params, "status");

        if (orderCode == null) {
            return new PremiumPaymentReturnResponse(
                    null,
                    null,
                    false,
                    false,
                    providerCode,
                    providerStatus,
                    null,
                    "Thiếu mã giao dịch PayOS"
            );
        }

        Optional<PremiumPayment> paymentOpt = premiumPaymentRepository.findByOrderCode(orderCode);
        if (paymentOpt.isEmpty()) {
            return new PremiumPaymentReturnResponse(
                    null,
                    orderCode,
                    false,
                    false,
                    providerCode,
                    providerStatus,
                    null,
                    "Không tìm thấy giao dịch Premium"
            );
        }

        PremiumPayment payment = paymentOpt.get();
        String paymentStatus = cancelled && payment.getStatus() == PremiumPaymentStatus.PENDING
                ? PremiumPaymentStatus.FAILED.name()
                : payment.getStatus().name();
        String resolvedProviderStatus = StringUtils.hasText(providerStatus)
                ? providerStatus
                : payment.getProviderStatus();
        boolean paymentSuccess = !cancelled && payment.getStatus() == PremiumPaymentStatus.PAID;

        return new PremiumPaymentReturnResponse(
                payment.getTxnRef(),
                payment.getOrderCode(),
                true,
                paymentSuccess,
                providerCode,
                resolvedProviderStatus,
                paymentStatus,
                resolveReturnMessage(paymentSuccess, cancelled, payment.getStatus())
        );
    }

    @Override
    @Transactional
    public PayosWebhookResponse handlePayosWebhook(PayosWebhookRequest request) {
        validatePayosConfig();
        if (!isWebhookSignatureValid(request)) {
            log.warn("PayOS webhook chữ ký không hợp lệ");
            return new PayosWebhookResponse("97", "Invalid signature", false);
        }

        Long orderCode = extractLong(request.data().get("orderCode"));
        if (orderCode == null) {
            return new PayosWebhookResponse("01", "Order not found", false);
        }

        PremiumPayment payment = premiumPaymentRepository.findByOrderCodeForUpdate(orderCode).orElse(null);
        if (payment == null) {
            return new PayosWebhookResponse("01", "Order not found", false);
        }

        // Pre-cutover orders have no purchase snapshot. Identity may already have granted them
        // before an old Platform response was lost; new receipts cannot prove otherwise.
        // Leave the order untouched for manual reconciliation instead of granting it again.
        if (payment.getStatus() == PremiumPaymentStatus.PENDING
                && (payment.getCatalogVersion() == null || payment.getEntitlementSnapshot() == null)) {
            return new PayosWebhookResponse("98", "Legacy order requires manual reconciliation", false);
        }

        updatePayosFields(payment, request);

        if (!isPayosPaymentSuccess(request)) {
            premiumPaymentRepository.save(payment);
            return new PayosWebhookResponse("00", "Confirm Success", true);
        }

        if (!isAmountValid(request.data(), payment)) {
            if (payment.getStatus() == PremiumPaymentStatus.PENDING) {
                payment.setStatus(PremiumPaymentStatus.FAILED);
            }
            premiumPaymentRepository.save(payment);
            return new PayosWebhookResponse("04", "Invalid amount", false);
        }

        if (payment.getStatus() != PremiumPaymentStatus.PENDING) {
            premiumPaymentRepository.save(payment);
            return new PayosWebhookResponse("00", "Order already confirmed", true);
        }

        Optional<Instant> paidAtOpt = resolvePaidAt(request.data());
        if (paidAtOpt.isEmpty()) {
            payment.setProviderStatus("PENDING_PAYMENT_TIME");
            premiumPaymentRepository.save(payment);
            return new PayosWebhookResponse("98", "Missing payment time", false);
        }

        Instant paidAt = paidAtOpt.get();
        payment.setPaidAt(paidAt);
        if (isPaymentExpired(payment, paidAt)) {
            payment.setStatus(PremiumPaymentStatus.FAILED);
            payment.setProviderStatus("EXPIRED");
        } else {
            payment.setStatus(PremiumPaymentStatus.PAID);
            payment.setProviderStatus("PAID");
            activatePremium(payment, paidAt);
        }
        premiumPaymentRepository.save(payment);
        return new PayosWebhookResponse("00", "Confirm Success", true);
    }

    private PremiumPayment createPendingPayment(String userId, PremiumRegisterRequest request, long amountVnd, Instant expiresAt) {
        for (int attempt = 0; attempt < 5; attempt++) {
            PremiumPayment payment = PremiumPayment.builder()
                    .userId(userId)
                    .packageType(request.packageType())
                    .amountVnd(amountVnd)
                    .txnRef(generateTxnRef())
                    .orderCode(generateUniqueOrderCode())
                    .orderInfo("Thanh toan goi Premium " + request.packageType().name())
                    .provider(PROVIDER_PAYOS)
                    .expiresAt(expiresAt)
                    .build();
            try {
                return premiumPaymentRepository.save(payment);
            } catch (DataIntegrityViolationException exception) {
                if (attempt == 4) {
                    throw new AppException(ErrorCode.PREMIUM_PAYMENT_CREATE_FAILED);
                }
            }
        }
        throw new AppException(ErrorCode.PREMIUM_PAYMENT_CREATE_FAILED);
    }

    private void activatePremium(PremiumPayment payment, Instant paidAt) {
        authApiClient.grantPremium(payment.getUserId(), payment.getPackageType(), "PAYOS:" + payment.getId());
    }

    private boolean isWebhookSignatureValid(PayosWebhookRequest request) {
        return request != null
                && PayosSignatureUtil.verifyWebhookSignature(
                request.data(),
                request.signature(),
                payosProperties.getChecksumKey()
        );
    }

    private boolean isPayosPaymentSuccess(PayosWebhookRequest request) {
        return Boolean.TRUE.equals(request.success())
                && SUCCESS_CODE.equals(request.code())
                && SUCCESS_CODE.equals(asString(request.data().get("code")));
    }

    private void updatePayosFields(PremiumPayment payment, PayosWebhookRequest request) {
        Map<String, Object> data = request.data();
        payment.setProvider(PROVIDER_PAYOS);
        payment.setProviderPaymentLinkId(firstObjectText(data, "paymentLinkId", "id"));
        payment.setProviderReference(firstObjectText(data, "reference", "transactionId"));
        payment.setProviderCode(firstObjectText(data, "code"));
        payment.setProviderDescription(firstObjectText(data, "desc"));
        String dataStatus = firstObjectText(data, "status");
        if (StringUtils.hasText(dataStatus)) {
            payment.setProviderStatus(dataStatus);
        } else if (Boolean.TRUE.equals(request.success()) && SUCCESS_CODE.equals(request.code())) {
            payment.setProviderStatus("PAID");
        } else {
            payment.setProviderStatus("FAILED");
        }
    }

    private boolean isAmountValid(Map<String, Object> data, PremiumPayment payment) {
        Long paidAmount = extractLong(data.get("amount"));
        String currency = asString(data.get("currency"));
        boolean currencyValid = !StringUtils.hasText(currency) || CURRENCY.equalsIgnoreCase(currency);
        return paidAmount != null && paidAmount.equals(payment.getAmountVnd()) && currencyValid;
    }

    private boolean isPaymentExpired(PremiumPayment payment, Instant paidAt) {
        return payment.getExpiresAt() != null && paidAt.isAfter(payment.getExpiresAt());
    }

    private Optional<Instant> resolvePaidAt(Map<String, Object> data) {
        String transactionDateTime = asString(data.get("transactionDateTime"));
        if (!StringUtils.hasText(transactionDateTime)) {
            return Optional.empty();
        }
        try {
            return Optional.of(LocalDateTime.parse(transactionDateTime, PAYOS_TRANSACTION_DATE_FORMATTER)
                    .atZone(VIETNAM_ZONE)
                    .toInstant());
        } catch (DateTimeParseException exception) {
            return Optional.empty();
        }
    }

    private String resolveReturnMessage(boolean paymentSuccess, boolean cancelled, PremiumPaymentStatus status) {
        if (paymentSuccess) {
            return "Thanh toán Premium thành công";
        }
        if (cancelled) {
            return "Thanh toán PayOS đã bị hủy";
        }
        if (status == PremiumPaymentStatus.PENDING) {
            return "PayOS đang xác nhận giao dịch, vui lòng kiểm tra lại sau ít phút";
        }
        return "Thanh toán Premium chưa thành công";
    }

    private boolean isCancelledReturn(Map<String, String> params) {
        String cancel = firstText(params, "cancel", "cancelled", "canceled");
        String status = firstText(params, "status");
        return "true".equalsIgnoreCase(cancel)
                || "1".equals(cancel)
                || "CANCELLED".equalsIgnoreCase(status)
                || "CANCELED".equalsIgnoreCase(status);
    }

    private Long extractOrderCodeFromParams(Map<String, String> params) {
        return extractLong(firstText(params, "orderCode", "order_code", "ordercode"));
    }

    private String firstText(Map<String, String> params, String... keys) {
        if (params == null) {
            return null;
        }
        for (String key : keys) {
            String value = params.get(key);
            if (StringUtils.hasText(value)) {
                return value;
            }
            for (Map.Entry<String, String> entry : params.entrySet()) {
                if (entry.getKey() != null
                        && entry.getKey().equalsIgnoreCase(key)
                        && StringUtils.hasText(entry.getValue())) {
                    return entry.getValue();
                }
            }
        }
        return null;
    }

    private String firstObjectText(Map<String, Object> data, String... keys) {
        if (data == null) {
            return null;
        }
        for (String key : keys) {
            String value = asString(data.get(key));
            if (StringUtils.hasText(value)) {
                return value;
            }
            for (Map.Entry<String, Object> entry : data.entrySet()) {
                if (entry.getKey() != null && entry.getKey().equalsIgnoreCase(key)) {
                    value = asString(entry.getValue());
                    if (StringUtils.hasText(value)) {
                        return value;
                    }
                }
            }
        }
        return null;
    }

    private Long extractLong(Object value) {
        if (value instanceof Number number) {
            return number.longValue();
        }
        String text = asString(value);
        if (!StringUtils.hasText(text)) {
            return null;
        }
        try {
            return Long.parseLong(text);
        } catch (NumberFormatException exception) {
            return null;
        }
    }

    private String asString(Object value) {
        if (value == null) {
            return null;
        }
        return String.valueOf(value);
    }

    private void validatePayosConfig() {
        if (!StringUtils.hasText(payosProperties.getBaseUrl())
                || !StringUtils.hasText(payosProperties.getClientId())
                || !StringUtils.hasText(payosProperties.getApiKey())
                || !StringUtils.hasText(payosProperties.getChecksumKey())
                || !StringUtils.hasText(payosProperties.getReturnUrl())
                || !StringUtils.hasText(payosProperties.getCancelUrl())) {
            throw new AppException(ErrorCode.PREMIUM_PAYMENT_CONFIG_MISSING);
        }
    }

    private String buildPayosDescription(Long orderCode) {
        return "PREMIUM " + orderCode;
    }

    private String generateTxnRef() {
        String timestamp = ZonedDateTime.ofInstant(Instant.now(), VIETNAM_ZONE).format(TXN_REF_DATE_FORMATTER);
        String random = UUID.randomUUID().toString().replace("-", "").substring(0, 12).toUpperCase(Locale.ROOT);
        return "PREM" + timestamp + random;
    }

    private Long generateUniqueOrderCode() {
        for (int attempt = 0; attempt < 10; attempt++) {
            Long orderCode = generateOrderCode();
            if (!premiumPaymentRepository.existsByOrderCode(orderCode)) {
                return orderCode;
            }
        }
        throw new AppException(ErrorCode.PREMIUM_PAYMENT_CREATE_FAILED);
    }

    private Long generateOrderCode() {
        return Instant.now().getEpochSecond() * 1000 + ThreadLocalRandom.current().nextLong(1000);
    }
}
