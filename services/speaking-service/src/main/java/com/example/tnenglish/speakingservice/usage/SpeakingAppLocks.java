package com.example.tnenglish.speakingservice.usage;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * SQL Server's JDBC driver enables SET IMPLICIT_TRANSACTIONS ON when autoCommit is false,
 * and EXEC sp_getapplock alone does not start an implicit transaction (@@TRANCOUNT stays 0 -> -999).
 * The zero-row catalog read opens @@TRANCOUNT=1 inside @Transactional without touching app tables,
 * while still failing closed (-999) if mistakenly called with autoCommit=true.
 */
public final class SpeakingAppLocks {
    static final String SQL = "DECLARE @prime int = (SELECT TOP 1 1 FROM sys.objects WHERE 1=0); "
            + "DECLARE @result int; EXEC @result = sp_getapplock ?, 'Exclusive', 'Transaction', ?; SELECT @result";

    private SpeakingAppLocks() {}

    public static void acquire(JdbcTemplate jdbc, String resource, int timeoutMs, SpeakingErrorCode onFailure) {
        Integer code = jdbc.queryForObject(SQL, Integer.class, resource, timeoutMs);
        if (code == null || code < 0) throw new AppException(onFailure);
    }
}
