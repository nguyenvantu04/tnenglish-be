package com.example.tnenglish.authservice.repository;

import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.enums.AuthProvider;
import com.example.tnenglish.authservice.enums.Plan;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.Optional;

@Repository
public interface UserRepository extends JpaRepository<User, String>, JpaSpecificationExecutor<User> {
    Optional<User> findByEmailIgnoreCase(String email);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT u FROM User u WHERE lower(u.email) = lower(:email)")
    Optional<User> findByEmailForUpdate(@Param("email") String email);

    boolean existsByEmailIgnoreCase(String email);

    Optional<User> findByOauthProviderAndOauthId(AuthProvider oauthProvider, String oauthId);

    Optional<User> findByUserName(String userName);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT u FROM User u WHERE u.id = :id")
    Optional<User> findByIdForUpdate(@Param("id") String id);

    /** Database-side increment avoids stale profile/login saves restoring an older version. */
    @Modifying(flushAutomatically = true)
    @Query("UPDATE User u SET u.securityVersion = u.securityVersion + 1 WHERE u.id = :id")
    int incrementSecurityVersion(@Param("id") String id);

    /** Link only OAuth columns: never merge a detached stale role/deactivation snapshot. */
    @Modifying
    @org.springframework.transaction.annotation.Transactional
    @Query("""
            UPDATE User u SET u.oauthProvider = :provider, u.oauthId = :oauthId, u.emailVerified = true
            WHERE u.id = :id AND u.deactivatedAt IS NULL
              AND u.oauthProvider IS NULL AND u.passwordHash IS NULL
            """)
    int linkOAuthIfActive(@Param("id") String id, @Param("provider") AuthProvider provider,
                          @Param("oauthId") String oauthId);

    boolean existsByUserNameIgnoreCase(String userName);

    long countByDeactivatedAtIsNull();

    long countByCreatedAtAfter(Instant after);

    long countByPlanAndPremiumExpiresAtAfterAndDeactivatedAtIsNull(Plan plan, Instant now);

    @Query("""
            SELECT COUNT(u) FROM User u
            WHERE u.plan = :plan
              AND u.deactivatedAt IS NULL
              AND (u.premiumExpiresAt IS NULL OR u.premiumExpiresAt <= :now)
            """)
    long countExpiredOrInvalidPremiumUsers(@Param("plan") Plan plan, @Param("now") Instant now);
}
