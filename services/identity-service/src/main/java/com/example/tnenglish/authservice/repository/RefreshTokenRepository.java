package com.example.tnenglish.authservice.repository;

import com.example.tnenglish.authservice.entity.RefreshToken;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.Optional;

@Repository
public interface RefreshTokenRepository extends JpaRepository<RefreshToken, String> {
    Optional<RefreshToken> findByTokenRefreshAndRevokedFalse(String tokenRefresh);

    @Modifying
    @Query("UPDATE RefreshToken r SET r.revoked = true, r.revokedAt = :revokedAt WHERE r.user.id = :userId AND r.revoked = false")
    int revokeActiveTokensByUserId(@Param("userId") String userId, @Param("revokedAt") Instant revokedAt);
}
