package com.example.tnenglish.repository;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.AuthProvider;
import com.example.tnenglish.enums.Plan;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.Optional;

@Repository
public interface UserRepository extends JpaRepository<User, String>, JpaSpecificationExecutor<User> {
    Optional<User> findByEmailIgnoreCase(String email);

    boolean existsByEmailIgnoreCase(String email);

    Optional<User> findByOauthProviderAndOauthId(AuthProvider oauthProvider, String oauthId);

    Optional<User> findByUserName(String userName);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT u FROM User u WHERE u.id = :id")
    Optional<User> findByIdForUpdate(@Param("id") String id);

    boolean existsByUserNameIgnoreCase(String userName);

    Page<User> findByUserNameContainingIgnoreCaseOrEmailContainingIgnoreCase(
            String userName, String email, Pageable pageable);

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
