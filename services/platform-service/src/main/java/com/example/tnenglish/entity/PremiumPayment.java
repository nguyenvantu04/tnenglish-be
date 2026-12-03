package com.example.tnenglish.entity;

import com.example.tnenglish.enums.PremiumPackage;
import com.example.tnenglish.enums.PremiumPaymentStatus;
import jakarta.persistence.*;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

@Entity
@NoArgsConstructor
@AllArgsConstructor
@Builder
@Getter
@Setter
@FieldDefaults(level = AccessLevel.PRIVATE)
@Table(
        name = "premium_payments",
        indexes = {
                @Index(name = "idx_premium_payments_user_id", columnList = "user_id"),
                @Index(name = "idx_premium_payments_txn_ref", columnList = "txn_ref"),
                @Index(name = "idx_premium_payments_order_code", columnList = "order_code")
        },
        uniqueConstraints = {
                @UniqueConstraint(name = "uk_premium_payments_txn_ref", columnNames = "txn_ref"),
                @UniqueConstraint(name = "uk_premium_payments_order_code", columnNames = "order_code")
        }
)
public class PremiumPayment {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(length = 36)
    String id;

    /** ID người dùng (khớp users.id bên auth-service) — tham chiếu thuần, không FK. */
    @Column(name = "user_id", nullable = false, length = 36)
    String userId;

    @Enumerated(EnumType.STRING)
    @Column(name = "package_type", nullable = false, length = 30)
    PremiumPackage packageType;

    @Column(name = "amount_vnd", nullable = false)
    Long amountVnd;

    /** Immutable purchase-time commercial description; existing orders intentionally remain null. */
    @Column(name = "catalog_version", length = 80)
    String catalogVersion;

    @Column(name = "entitlement_snapshot", columnDefinition = "nvarchar(max)")
    String entitlementSnapshot;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    PremiumPaymentStatus status = PremiumPaymentStatus.PENDING;

    @Column(name = "txn_ref", nullable = false, unique = true, length = 64)
    String txnRef;

    @Column(name = "order_code", nullable = false, unique = true)
    Long orderCode;

    @Column(name = "order_info", nullable = false, length = 255)
    String orderInfo;

    @Column(name = "expires_at", nullable = false)
    Instant expiresAt;

    @Column(name = "paid_at")
    Instant paidAt;

    @Column(name = "provider", length = 30)
    String provider;

    @Column(name = "provider_payment_link_id", length = 100)
    String providerPaymentLinkId;

    @Column(name = "provider_reference", length = 100)
    String providerReference;

    @Column(name = "provider_status", length = 30)
    String providerStatus;

    @Column(name = "provider_code", length = 20)
    String providerCode;

    @Column(name = "provider_description", length = 255)
    String providerDescription;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    Instant updatedAt;
}
