package com.example.tnenglish;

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
import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.PremiumPackage;
import com.example.tnenglish.enums.PremiumPaymentStatus;
import com.example.tnenglish.enums.Role;
import com.example.tnenglish.repository.PremiumPaymentRepository;
import com.example.tnenglish.repository.UserRepository;
import com.example.tnenglish.service.impl.PremiumGrantService;
import com.example.tnenglish.service.impl.PremiumImplement;
import com.example.tnenglish.util.CurrentUserProvider;
import com.example.tnenglish.util.PayosSignatureUtil;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.atLeast;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class PremiumImplementTest {
    private static final ZoneId VIETNAM_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final String SECRET = "payos-checksum-secret";
    private static final Long ORDER_CODE = 1_781_000_001_001L;

    @Mock
    CurrentUserProvider currentUserProvider;
    @Mock
    PremiumPaymentRepository premiumPaymentRepository;
    @Mock
    UserRepository userRepository;
    @Mock
    PayosClient payosClient;

    PremiumImplement premiumService;
    PayosProperties payosProperties;

    @BeforeEach
    void setUp() {
        payosProperties = new PayosProperties();
        payosProperties.setBaseUrl("https://api-merchant.payos.vn");
        payosProperties.setClientId("client-id");
        payosProperties.setApiKey("api-key");
        payosProperties.setChecksumKey(SECRET);
        payosProperties.setReturnUrl("http://localhost:4200/premium/return");
        payosProperties.setCancelUrl("http://localhost:4200/premium/cancel");
        payosProperties.setPaymentExpireMinutes(15);

        PremiumPackageProperties premiumPackageProperties = new PremiumPackageProperties();
        PremiumGrantService premiumGrantService = new PremiumGrantService(userRepository);
        premiumService = new PremiumImplement(
                currentUserProvider,
                premiumPaymentRepository,
                premiumPackageProperties,
                premiumGrantService,
                payosProperties,
                payosClient
        );

        lenient().when(premiumPaymentRepository.save(any(PremiumPayment.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));
        lenient().when(userRepository.save(any(User.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));
        lenient().when(payosClient.createPaymentLink(anyLong(), anyLong(), anyString(), any(Instant.class)))
                .thenReturn(new PayosPaymentLinkData(
                        null,
                        50_000L,
                        "PREMIUM",
                        "payos-link-id",
                        "https://pay.payos.vn/web/checkout/abc",
                        null,
                        "PENDING",
                        "VND"
                ));
    }

    @Test
    void registerPremiumCreatesPendingPaymentAndPayosCheckoutUrl() {
        User user = user(Plan.FREE, null);
        when(currentUserProvider.getCurrentUser()).thenReturn(user);

        PremiumPaymentResponse response = premiumService.registerPremium(
                new PremiumRegisterRequest(PremiumPackage.ONE_MONTH),
                "127.0.0.1"
        );

        assertThat(response.txnRef()).startsWith("PREM");
        assertThat(response.packageType()).isEqualTo("ONE_MONTH");
        assertThat(response.amountVnd()).isEqualTo(50_000L);
        assertThat(response.paymentUrl()).isEqualTo("https://pay.payos.vn/web/checkout/abc");
        verify(payosClient).createPaymentLink(anyLong(), eq(50_000L), anyString(), any(Instant.class));
        verify(premiumPaymentRepository, atLeast(2)).save(any(PremiumPayment.class));
    }

    @Test
    void handlePayosWebhookMarksPaymentPaidAndActivatesPremium() {
        User user = user(Plan.FREE, null);
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));

        PayosWebhookResponse response = premiumService.handlePayosWebhook(successWebhook(ORDER_CODE, 50_000L));

        Instant paidAt = LocalDateTime.of(2026, 6, 8, 9, 0, 0)
                .atZone(VIETNAM_ZONE)
                .toInstant();
        assertThat(response.code()).isEqualTo("00");
        assertThat(payment.getStatus()).isEqualTo(PremiumPaymentStatus.PAID);
        assertThat(payment.getPaidAt()).isEqualTo(paidAt);
        assertThat(payment.getProviderStatus()).isEqualTo("PAID");
        assertThat(user.getPlan()).isEqualTo(Plan.PREMIUM);
        assertThat(user.getPremiumStartedAt()).isEqualTo(paidAt);
        assertThat(user.getPremiumExpiresAt()).isEqualTo(
                LocalDateTime.of(2026, 7, 8, 9, 0, 0).atZone(VIETNAM_ZONE).toInstant()
        );
    }

    @Test
    void handlePayosWebhookExtendsFromCurrentExpiryWhenPremiumIsStillActive() {
        Instant currentExpiry = LocalDateTime.of(2026, 7, 1, 0, 0, 0)
                .atZone(VIETNAM_ZONE)
                .toInstant();
        User user = user(Plan.PREMIUM, currentExpiry);
        user.setPremiumStartedAt(LocalDateTime.of(2026, 6, 1, 0, 0, 0).atZone(VIETNAM_ZONE).toInstant());
        PremiumPayment payment = pendingPayment(user, PremiumPackage.THREE_MONTHS, 120_000L);
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));

        premiumService.handlePayosWebhook(successWebhook(ORDER_CODE, 120_000L));

        assertThat(user.getPremiumExpiresAt()).isEqualTo(
                LocalDateTime.of(2026, 10, 1, 0, 0, 0).atZone(VIETNAM_ZONE).toInstant()
        );
    }

    @Test
    void handlePayosWebhookIsIdempotentForPaidPayment() {
        User user = user(Plan.PREMIUM, Instant.now().plusSeconds(3600));
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        payment.setStatus(PremiumPaymentStatus.PAID);
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));

        PayosWebhookResponse response = premiumService.handlePayosWebhook(successWebhook(ORDER_CODE, 50_000L));

        assertThat(response.code()).isEqualTo("00");
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void handlePayosWebhookRejectsInvalidSignatureBeforeDbLookup() {
        PayosWebhookRequest request = successWebhook(ORDER_CODE, 50_000L);
        request.data().put("amount", 999_000L);

        PayosWebhookResponse response = premiumService.handlePayosWebhook(request);

        assertThat(response.code()).isEqualTo("97");
        verify(premiumPaymentRepository, never()).findByOrderCodeForUpdate(anyLong());
    }

    @Test
    void handlePayosWebhookRejectsMismatchedAmountWithoutActivatingPremium() {
        User user = user(Plan.FREE, null);
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));

        PayosWebhookResponse response = premiumService.handlePayosWebhook(successWebhook(ORDER_CODE, 999_000L));

        assertThat(response.code()).isEqualTo("04");
        assertThat(payment.getStatus()).isEqualTo(PremiumPaymentStatus.FAILED);
        assertThat(user.getPlan()).isEqualTo(Plan.FREE);
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void handlePayosWebhookDoesNotActivateExpiredPayment() {
        User user = user(Plan.FREE, null);
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        payment.setExpiresAt(LocalDateTime.of(2026, 6, 8, 8, 59, 59).atZone(VIETNAM_ZONE).toInstant());
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));

        PayosWebhookResponse response = premiumService.handlePayosWebhook(successWebhook(ORDER_CODE, 50_000L));

        assertThat(response.code()).isEqualTo("00");
        assertThat(payment.getStatus()).isEqualTo(PremiumPaymentStatus.FAILED);
        assertThat(payment.getProviderStatus()).isEqualTo("EXPIRED");
        assertThat(user.getPlan()).isEqualTo(Plan.FREE);
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void handlePayosWebhookDoesNotActivateNonSuccessProviderEvent() {
        User user = user(Plan.FREE, null);
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));

        PayosWebhookResponse response = premiumService.handlePayosWebhook(failedWebhook(ORDER_CODE, 50_000L));

        assertThat(response.code()).isEqualTo("00");
        assertThat(payment.getStatus()).isEqualTo(PremiumPaymentStatus.PENDING);
        assertThat(user.getPlan()).isEqualTo(Plan.FREE);
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void handlePayosWebhookAllowsSuccessAfterEarlierNonSuccessProviderEvent() {
        User user = user(Plan.FREE, null);
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));

        premiumService.handlePayosWebhook(failedWebhook(ORDER_CODE, 50_000L));
        PayosWebhookResponse response = premiumService.handlePayosWebhook(successWebhook(ORDER_CODE, 50_000L));

        assertThat(response.code()).isEqualTo("00");
        assertThat(payment.getStatus()).isEqualTo(PremiumPaymentStatus.PAID);
        assertThat(user.getPlan()).isEqualTo(Plan.PREMIUM);
    }

    @Test
    void handlePayosWebhookRequiresProviderPaymentTimeForSuccess() {
        User user = user(Plan.FREE, null);
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        when(premiumPaymentRepository.findByOrderCodeForUpdate(ORDER_CODE)).thenReturn(Optional.of(payment));
        PayosWebhookRequest request = successWebhook(ORDER_CODE, 50_000L);
        request.data().remove("transactionDateTime");
        String signature = PayosSignatureUtil.hmacSha256(SECRET, PayosSignatureUtil.buildWebhookSignatureData(request.data()));
        request = new PayosWebhookRequest(request.code(), request.desc(), request.success(), request.data(), signature);

        PayosWebhookResponse response = premiumService.handlePayosWebhook(request);

        assertThat(response.code()).isEqualTo("98");
        assertThat(payment.getStatus()).isEqualTo(PremiumPaymentStatus.PENDING);
        assertThat(user.getPlan()).isEqualTo(Plan.FREE);
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void handlePayosReturnShowsPendingBeforeWebhook() {
        User user = user(Plan.FREE, null);
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        when(premiumPaymentRepository.findByOrderCode(ORDER_CODE)).thenReturn(Optional.of(payment));

        PremiumPaymentReturnResponse response = premiumService.handlePayosReturn(returnParams(ORDER_CODE, false));

        assertThat(response.verified()).isTrue();
        assertThat(response.paymentSuccess()).isFalse();
        assertThat(response.paymentStatus()).isEqualTo("PENDING");
        assertThat(response.message()).contains("xác nhận");
    }

    @Test
    void handlePayosReturnShowsSuccessAfterWebhook() {
        User user = user(Plan.PREMIUM, Instant.now().plusSeconds(3600));
        PremiumPayment payment = pendingPayment(user, PremiumPackage.ONE_MONTH, 50_000L);
        payment.setStatus(PremiumPaymentStatus.PAID);
        when(premiumPaymentRepository.findByOrderCode(ORDER_CODE)).thenReturn(Optional.of(payment));

        PremiumPaymentReturnResponse response = premiumService.handlePayosReturn(returnParams(ORDER_CODE, false));

        assertThat(response.verified()).isTrue();
        assertThat(response.paymentSuccess()).isTrue();
        assertThat(response.paymentStatus()).isEqualTo("PAID");
    }

    private PremiumPayment pendingPayment(User user, PremiumPackage packageType, long amountVnd) {
        lenient().when(userRepository.findByIdForUpdate(user.getId())).thenReturn(Optional.of(user));
        return PremiumPayment.builder()
                .user(user)
                .packageType(packageType)
                .amountVnd(amountVnd)
                .status(PremiumPaymentStatus.PENDING)
                .txnRef("TXN123")
                .orderCode(ORDER_CODE)
                .orderInfo("Thanh toan Premium")
                .provider("PAYOS")
                .expiresAt(Instant.now().plusSeconds(900))
                .build();
    }

    private User user(Plan plan, Instant premiumExpiresAt) {
        User user = new User();
        user.setId("user-1");
        user.setRole(Role.USER);
        user.setPlan(plan);
        user.setPremiumExpiresAt(premiumExpiresAt);
        return user;
    }

    private PayosWebhookRequest successWebhook(Long orderCode, Long amount) {
        Map<String, Object> data = webhookData(orderCode, amount);
        data.put("code", "00");
        data.put("desc", "Thành công");
        return signedWebhook("00", "success", true, data);
    }

    private PayosWebhookRequest failedWebhook(Long orderCode, Long amount) {
        Map<String, Object> data = webhookData(orderCode, amount);
        data.put("code", "01");
        data.put("desc", "Thất bại");
        return signedWebhook("01", "failed", false, data);
    }

    private Map<String, Object> webhookData(Long orderCode, Long amount) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("orderCode", orderCode);
        data.put("amount", amount);
        data.put("description", "PREMIUM " + orderCode);
        data.put("reference", "TF230204212323");
        data.put("transactionDateTime", "2026-06-08 09:00:00");
        data.put("currency", "VND");
        data.put("paymentLinkId", "payos-link-id");
        return data;
    }

    private PayosWebhookRequest signedWebhook(String code, String desc, boolean success, Map<String, Object> data) {
        String signature = PayosSignatureUtil.hmacSha256(SECRET, PayosSignatureUtil.buildWebhookSignatureData(data));
        return new PayosWebhookRequest(code, desc, success, data, signature);
    }

    private Map<String, String> returnParams(Long orderCode, boolean cancel) {
        Map<String, String> params = new LinkedHashMap<>();
        params.put("orderCode", String.valueOf(orderCode));
        params.put("code", "00");
        params.put("status", cancel ? "CANCELLED" : "PAID");
        params.put("cancel", String.valueOf(cancel));
        return params;
    }
}
