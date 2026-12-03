package com.example.tnenglish.vocabularyservice.wordlist.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Objects;
import java.util.UUID;

/** Durable product usage, separate from learning history and provider billing. Never holds a lock across AI calls. */
@Repository
public class WordLookupUsage {
    private final JdbcTemplate jdbc;
    private final TransactionTemplate tx;

    public WordLookupUsage(JdbcTemplate jdbc, PlatformTransactionManager manager) {
        this.jdbc = jdbc;
        this.tx = new TransactionTemplate(manager);
    }

    public static String requestId(String value) {
        if (value == null) return UUID.randomUUID().toString(); // Compatibility for older clients, not a retry guarantee.
        try { return UUID.fromString(value).toString(); }
        catch (RuntimeException ex) { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
    }

    public static String fingerprint(String body) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(body.getBytes(StandardCharsets.UTF_8))); }
        catch (java.security.NoSuchAlgorithmException ex) { throw new IllegalStateException(ex); }
    }

    /** Null means a new reservation. A successful replay returns the stored, validated response. */
    public String reserve(String user, String request, String hash, int limit, int hourlyLimit) {
        return tx.execute(status -> {
            lock("global");
            Integer complete = jdbc.queryForObject("SELECT COUNT(*) FROM dbo.word_lookup_tracking WHERE id=1 AND complete_from<=CONVERT(date,SYSUTCDATETIME())", Integer.class);
            if (complete == null || complete != 1) throw new AppException(VocabularyErrorCode.WORD_LOOKUP_AI_UNAVAILABLE);
            jdbc.update("UPDATE dbo.word_lookup_usage SET result_json=NULL WHERE result_json IS NOT NULL AND created_at<DATEADD(day,-7,SYSUTCDATETIME())");
            // An interrupted dispatch is uncertain: keep its charge, never dispatch it automatically again.
            jdbc.update("UPDATE dbo.word_lookup_usage SET state='UNKNOWN',updated_at=SYSUTCDATETIME() WHERE state='DISPATCHED' AND updated_at<DATEADD(minute,-2,SYSUTCDATETIME())");
            jdbc.update("UPDATE dbo.word_lookup_usage SET state='RELEASED',updated_at=SYSUTCDATETIME() WHERE state='HELD' AND updated_at<DATEADD(minute,-2,SYSUTCDATETIME())");
            var previous = jdbc.queryForList("SELECT body_hash,state,result_json FROM dbo.word_lookup_usage WHERE user_id=? AND request_id=CONVERT(uniqueidentifier,?)", user, request);
            if (!previous.isEmpty()) {
                var row = previous.getFirst();
                if (!Objects.equals(hash, row.get("body_hash"))) throw new AppException(VocabularyErrorCode.IDEMPOTENCY_KEY_REUSED);
                if ("SUCCEEDED".equals(row.get("state")) && row.get("result_json") instanceof String result) return result;
                if ("HELD".equals(row.get("state")) || "DISPATCHED".equals(row.get("state"))) busy();
                throw new AppException(VocabularyErrorCode.WORD_LOOKUP_AI_UNAVAILABLE);
            }
            Long active = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM dbo.word_lookup_usage WHERE state IN ('HELD','DISPATCHED')", Long.class);
            Long ownActive = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM dbo.word_lookup_usage WHERE user_id=? AND state IN ('HELD','DISPATCHED')", Long.class, user);
            if (active == null || ownActive == null || active >= 2 || ownActive > 0) busy();
            Long used = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM dbo.word_lookup_usage WHERE user_id=? AND period_key=CONVERT(date,SYSUTCDATETIME()) AND state<>'RELEASED'", Long.class, user);
            Long hourly = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM dbo.word_lookup_usage WHERE created_at>=DATEADD(hour,DATEDIFF(hour,0,SYSUTCDATETIME()),0) AND state<>'RELEASED'", Long.class);
            if (used == null || hourly == null || used >= limit || hourly >= hourlyLimit)
                throw new AppException(VocabularyErrorCode.WORD_LOOKUP_AI_LIMIT);
            jdbc.update("INSERT dbo.word_lookup_usage(user_id,request_id,body_hash,period_key,state) VALUES(?,CONVERT(uniqueidentifier,?),?,CONVERT(date,SYSUTCDATETIME()),'HELD')", user, request, hash);
            return null;
        });
    }

    public void dispatch(String user, String request) {
        if (jdbc.update("UPDATE dbo.word_lookup_usage SET state='DISPATCHED',updated_at=SYSUTCDATETIME() WHERE user_id=? AND request_id=CONVERT(uniqueidentifier,?) AND state='HELD'", user, request) != 1) busy();
    }

    public void succeed(String user, String request, String result) {
        if (jdbc.update("UPDATE dbo.word_lookup_usage SET state='SUCCEEDED',result_json=?,updated_at=SYSUTCDATETIME() WHERE user_id=? AND request_id=CONVERT(uniqueidentifier,?) AND state IN ('DISPATCHED','UNKNOWN')", result, user, request) != 1)
            throw new AppException(VocabularyErrorCode.WORD_LOOKUP_AI_UNAVAILABLE);
    }

    public void fail(String user, String request, boolean dispatched) {
        jdbc.update("UPDATE dbo.word_lookup_usage SET state=?,updated_at=SYSUTCDATETIME() WHERE user_id=? AND request_id=CONVERT(uniqueidentifier,?) AND state IN ('HELD','DISPATCHED')", dispatched ? "UNKNOWN" : "RELEASED", user, request);
    }

    private void lock(String resource) {
        Integer code = jdbc.queryForObject("DECLARE @prime int=(SELECT TOP 1 1 FROM sys.objects WHERE 1=0); DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=?,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=3000; SELECT @r", Integer.class, "word-lookup:" + resource);
        if (code == null || code < 0) busy();
    }

    private static void busy() { throw new AppException(VocabularyErrorCode.WORD_LOOKUP_AI_BUSY); }
}
