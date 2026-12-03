package com.example.tnenglish.listening.repository;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.listening.exception.ShadowingErrorCode;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.sql.Timestamp;
import java.time.Instant;

/** Shared, deletion-independent product consumption. Both submission paths use the same per-user SQL lock. */
@Repository
public class ShadowingUsage {
    private final JdbcTemplate jdbc;
    private final TransactionTemplate tx;

    public ShadowingUsage(@Qualifier("shadowingJdbc") JdbcTemplate jdbc,
            @Qualifier("shadowingTransactions") PlatformTransactionManager manager) {
        this.jdbc = jdbc;
        this.tx = new TransactionTemplate(manager);
    }

    /** Must join the submission transaction; provider work runs later in a worker, never under this lock. */
    public void consume(String user, String source, String operation, Instant since, int limit) {
        tx.executeWithoutResult(status -> {
            Integer code = jdbc.queryForObject("DECLARE @prime int=(SELECT TOP 1 1 FROM sys.objects WHERE 1=0); DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=?,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=3000; SELECT @r", Integer.class, "shadowing-usage:" + user);
            if (code == null || code < 0) throw new AppException(ShadowingErrorCode.USAGE_UNAVAILABLE);
            Long replay = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM shadowing.scoring_usage WHERE user_id=? AND source=? AND operation_id=?", Long.class, user, source, operation);
            if (replay != null && replay > 0) return;
            Long count = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM shadowing.scoring_usage WHERE user_id=? AND created_at>=?", Long.class, user, Timestamp.from(since));
            if (count == null || count >= limit) throw new AppException(ShadowingErrorCode.DAILY_LIMIT_REACHED);
            jdbc.update("INSERT shadowing.scoring_usage(user_id,source,operation_id) VALUES(?,?,?)", user, source, operation);
        });
    }
}
