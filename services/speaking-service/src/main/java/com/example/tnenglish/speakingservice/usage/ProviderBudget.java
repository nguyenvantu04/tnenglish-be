package com.example.tnenglish.speakingservice.usage;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

/** Tăng sổ riêng, không khóa session và không đụng row_version. */
@Service
public class ProviderBudget {
    static final int LIMIT = 12;
    private final JdbcTemplate jdbc;

    public ProviderBudget(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void reserve(UUID sessionId) {
        Integer code = jdbc.queryForObject(
                "DECLARE @result int; EXEC @result = sp_getapplock ?, 'Exclusive', 'Transaction', 3000; SELECT @result",
                Integer.class, "speaking-budget:" + sessionId);
        if (code == null || code < 0) throw new AppException(SpeakingErrorCode.QUOTA_EXCEEDED);
        jdbc.update("INSERT INTO speaking_provider_ledger(session_id, calls) SELECT ?, 0 WHERE NOT EXISTS (SELECT 1 FROM speaking_provider_ledger WITH (UPDLOCK, HOLDLOCK) WHERE session_id=?)",
                sessionId.toString(), sessionId.toString());
        int updated = jdbc.update("UPDATE speaking_provider_ledger SET calls = calls + 1 WHERE session_id=? AND calls < ?",
                sessionId.toString(), LIMIT);
        if (updated != 1) throw new AppException(SpeakingErrorCode.QUOTA_EXCEEDED);
    }
}
