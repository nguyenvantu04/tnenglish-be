package com.example.tnenglish.repository;

import com.example.tnenglish.entity.PremiumPayment;
import com.example.tnenglish.enums.PremiumPaymentStatus;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public interface PremiumPaymentRepository extends JpaRepository<PremiumPayment, String> {
    Optional<PremiumPayment> findByTxnRef(String txnRef);

    Optional<PremiumPayment> findByOrderCode(Long orderCode);

    boolean existsByOrderCode(Long orderCode);

    long countByStatus(PremiumPaymentStatus status);

    long countByStatusAndPaidAtAfter(PremiumPaymentStatus status, Instant after);

    @Query("SELECT COALESCE(SUM(p.amountVnd), 0) FROM PremiumPayment p WHERE p.status = :status")
    Long sumAmountVndByStatus(@Param("status") PremiumPaymentStatus status);

    @Query("SELECT COALESCE(SUM(p.amountVnd), 0) FROM PremiumPayment p WHERE p.status = :status AND p.paidAt >= :after")
    Long sumAmountVndByStatusAndPaidAtAfter(
            @Param("status") PremiumPaymentStatus status,
            @Param("after") Instant after);

    @Query("SELECT p FROM PremiumPayment p JOIN FETCH p.user " +
            "WHERE p.createdAt >= :from AND p.createdAt < :to ORDER BY p.createdAt DESC")
    List<PremiumPayment> findAllPaymentsInRange(@Param("from") Instant from, @Param("to") Instant to);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT p FROM PremiumPayment p JOIN FETCH p.user WHERE p.txnRef = :txnRef")
    Optional<PremiumPayment> findByTxnRefForUpdate(@Param("txnRef") String txnRef);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT p FROM PremiumPayment p JOIN FETCH p.user WHERE p.orderCode = :orderCode")
    Optional<PremiumPayment> findByOrderCodeForUpdate(@Param("orderCode") Long orderCode);
}
