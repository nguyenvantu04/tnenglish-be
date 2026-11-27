package com.example.tnenglish.speakingservice.usage;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class SpeakingAppLocksTest {
    @Test
    void sqlPrimesImplicitTransactionWithoutNestedBeginTran() {
        assertTrue(SpeakingAppLocks.SQL.startsWith("DECLARE @prime int = (SELECT TOP 1 1 FROM sys.objects WHERE 1=0);"));
        assertFalse(SpeakingAppLocks.SQL.toUpperCase().contains("BEGIN TRAN"));
    }

    @Test
    void acceptsZeroAndPositiveReturnCodesAndRejectsNegativeOrNull() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.queryForObject(eq(SpeakingAppLocks.SQL), eq(Integer.class), eq("speaking-user:u1"), eq(5000)))
                .thenReturn(0, 1, -999, null);
        assertDoesNotThrow(() -> SpeakingAppLocks.acquire(jdbc, "speaking-user:u1", 5000, SpeakingErrorCode.AUTH_UNAVAILABLE));
        assertDoesNotThrow(() -> SpeakingAppLocks.acquire(jdbc, "speaking-user:u1", 5000, SpeakingErrorCode.AUTH_UNAVAILABLE));
        AppException txError = assertThrows(AppException.class,
                () -> SpeakingAppLocks.acquire(jdbc, "speaking-user:u1", 5000, SpeakingErrorCode.AUTH_UNAVAILABLE));
        assertEquals(SpeakingErrorCode.AUTH_UNAVAILABLE, txError.getErrorCode());
        assertThrows(AppException.class,
                () -> SpeakingAppLocks.acquire(jdbc, "speaking-user:u1", 5000, SpeakingErrorCode.AUTH_UNAVAILABLE));
    }
}
