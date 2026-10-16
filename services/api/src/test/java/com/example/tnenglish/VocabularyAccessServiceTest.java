package com.example.tnenglish;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.Role;
import com.example.tnenglish.repository.VocabularyRepository;
import com.example.tnenglish.repository.VocabularySetRepository;
import com.example.tnenglish.repository.WordSetRepository;
import com.example.tnenglish.service.impl.VocabularyAccessService;
import com.example.tnenglish.util.CurrentUserProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class VocabularyAccessServiceTest {
    @Mock
    VocabularySetRepository vocabularySetRepository;
    @Mock
    WordSetRepository wordSetRepository;
    @Mock
    VocabularyRepository vocabularyRepository;
    @Mock
    CurrentUserProvider currentUserProvider;

    VocabularyAccessService vocabularyAccessService;

    @BeforeEach
    void setUp() {
        vocabularyAccessService = new VocabularyAccessService(
                vocabularySetRepository,
                wordSetRepository,
                vocabularyRepository,
                currentUserProvider
        );
    }

    @Test
    void currentUserHasPremiumAccessChecksRolePlanAndExpiry() {
        User activePremiumUser = user(Role.USER, Plan.PREMIUM, Instant.now().plusSeconds(3600));
        when(currentUserProvider.getCurrentUser()).thenReturn(activePremiumUser);
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isTrue();

        User expiredPremiumUser = user(Role.USER, Plan.PREMIUM, Instant.now().minusSeconds(3600));
        when(currentUserProvider.getCurrentUser()).thenReturn(expiredPremiumUser);
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isFalse();

        User freeUser = user(Role.USER, Plan.FREE, null);
        when(currentUserProvider.getCurrentUser()).thenReturn(freeUser);
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isFalse();

        User adminUser = user(Role.ADMIN, Plan.FREE, null);
        when(currentUserProvider.getCurrentUser()).thenReturn(adminUser);
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isTrue();
    }

    private User user(Role role, Plan plan, Instant premiumExpiresAt) {
        User user = new User();
        user.setRole(role);
        user.setPlan(plan);
        user.setPremiumExpiresAt(premiumExpiresAt);
        return user;
    }
}
