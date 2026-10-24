package com.example.tnenglish;

import com.example.tnenglish.client.AuthApiClient;
import com.example.tnenglish.dto.response.InternalUserSummaryView;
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

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.when;

/** Sau tách auth: role từ JWT claim, premium từ AuthApiClient (mock). */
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
    @Mock
    AuthApiClient authApiClient;

    VocabularyAccessService vocabularyAccessService;

    @BeforeEach
    void setUp() {
        vocabularyAccessService = new VocabularyAccessService(
                vocabularySetRepository,
                wordSetRepository,
                vocabularyRepository,
                currentUserProvider,
                authApiClient
        );
        lenient().when(currentUserProvider.getCurrentUserId()).thenReturn("user-1");
    }

    @Test
    void premiumAccessChecksRoleClaimAndPremiumSummary() {
        // ADMIN theo claim role trong token → true, không cần hỏi auth-service.
        when(currentUserProvider.getCurrentRole()).thenReturn(Role.ADMIN.name());
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isTrue();

        // USER thường + premium còn hạn (auth trả premiumActive=true).
        when(currentUserProvider.getCurrentRole()).thenReturn(Role.USER.name());
        when(authApiClient.getSummary("user-1")).thenReturn(summary(true));
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isTrue();

        // USER thường, premium hết hạn.
        when(authApiClient.getSummary("user-1")).thenReturn(summary(false));
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isFalse();

        // auth-service không phản hồi → từ chối an toàn.
        when(authApiClient.getSummary(anyString())).thenReturn(null);
        assertThat(vocabularyAccessService.currentUserHasPremiumAccess()).isFalse();
    }

    private InternalUserSummaryView summary(boolean premiumActive) {
        return new InternalUserSummaryView(
                "user-1", "a@b.c", "tester", null, Role.USER.name(), 15,
                "FREE", null, premiumActive, false);
    }
}
