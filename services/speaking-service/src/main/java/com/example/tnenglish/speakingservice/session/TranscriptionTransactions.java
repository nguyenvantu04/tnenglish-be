package com.example.tnenglish.speakingservice.session;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

/** Short DB transactions only. Audio/provider execution never occurs while holding the user lock. */
@Service
public class TranscriptionTransactions {
    private final JdbcTemplate jdbc;
    private final SessionRepository sessions;

    public TranscriptionTransactions(JdbcTemplate jdbc, SessionRepository sessions) {
        this.jdbc = jdbc;
        this.sessions = sessions;
    }

    public record Claim(UUID id, UUID token, String transcript, boolean duplicate) {}
    private record Stored(UUID id, UUID token, String hash, String status, Instant lease, String text, String consumedKey) {}

    public static String requestHash(byte[] audio, String mime) {
        try {
            var digest = MessageDigest.getInstance("SHA-256");
            digest.update(mime.getBytes(StandardCharsets.UTF_8));
            digest.update((byte) 0);
            digest.update(audio);
            return HexFormat.of().formatHex(digest.digest());
        } catch (java.security.NoSuchAlgorithmException exception) {
            throw new IllegalStateException(exception);
        }
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public Claim claim(String userId, UUID sessionId, String key, String hash) {
        lock(userId);
        live(userId, sessionId);
        var rows = rows(sessionId, "request_key=?", key);
        if (!rows.isEmpty()) {
            Stored row = rows.getFirst();
            if (!hash.equals(row.hash())) throw new AppException(SpeakingErrorCode.EVENT_CONFLICT);
            if ("SUCCEEDED".equals(row.status())) return new Claim(row.id(), row.token(), row.text(), true);
            // Unknown provider outcomes are terminal for this operation key, never auto-replayed as another paid call.
            if ("FAILED".equals(row.status()) || !row.lease().isAfter(Instant.now())) {
                jdbc.update("UPDATE speaking_transcriptions SET status='FAILED' WHERE id=? AND status='PROCESSING'", row.id().toString());
                return new Claim(row.id(), row.token(), null, true);
            }
            throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        }
        if (active(sessionId) || count("SELECT COUNT(*) FROM speaking_answer_claims WHERE session_id=? AND status='PROCESSING' AND lease_until>?", sessionId.toString(), java.sql.Timestamp.from(Instant.now())) > 0) {
            throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        }
        if (count("SELECT COUNT(*) FROM speaking_transcriptions WHERE session_id=?", sessionId.toString()) >= 24
                || count("SELECT COUNT(*) FROM speaking_turns WHERE session_id=?", sessionId.toString()) >= 24) {
            throw new AppException(SpeakingErrorCode.QUOTA_EXCEEDED);
        }
        UUID id = UUID.randomUUID();
        UUID token = UUID.randomUUID();
        Instant now = Instant.now();
        jdbc.update("INSERT INTO speaking_transcriptions(id,session_id,request_key,body_hash,status,claim_token,lease_until,created_at) VALUES(?,?,?,?,'PROCESSING',?,?,?)",
                id.toString(), sessionId.toString(), key, hash, token.toString(), java.sql.Timestamp.from(now.plusSeconds(60)), java.sql.Timestamp.from(now));
        return new Claim(id, token, null, false);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void complete(String userId, UUID sessionId, Claim claim, String transcript) {
        lock(userId);
        live(userId, sessionId);
        String clean = transcript == null ? "" : transcript.strip();
        if (clean.isBlank() || clean.length() > 500) throw new AppException(SpeakingErrorCode.INSUFFICIENT_EVIDENCE);
        int changed = jdbc.update("UPDATE speaking_transcriptions SET status='SUCCEEDED',transcript=? WHERE id=? AND session_id=? AND claim_token=? AND status='PROCESSING' AND lease_until>?",
                clean, claim.id().toString(), sessionId.toString(), claim.token().toString(), java.sql.Timestamp.from(Instant.now()));
        if (changed != 1) throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void fail(String userId, UUID sessionId, Claim claim) {
        lock(userId);
        jdbc.update("UPDATE speaking_transcriptions SET status='FAILED',transcript=NULL WHERE id=? AND session_id=? AND claim_token=? AND status='PROCESSING'",
                claim.id().toString(), sessionId.toString(), claim.token().toString());
    }

    /** Called under AnswerTransactions' owner lock and same transaction, so consumption rolls back with the answer claim. */
    @Transactional(propagation = Propagation.MANDATORY)
    public String consume(UUID sessionId, UUID transcriptionId, String answerKey, String requestedMode, String text) {
        if (active(sessionId)) throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        if (transcriptionId == null) {
            if (!"TEXT".equals(requestedMode)) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
            return "TEXT";
        }
        var candidates = rows(sessionId, "id=?", transcriptionId.toString());
        if (candidates.isEmpty()) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        var stored = candidates.getFirst();
        if (!"SUCCEEDED".equals(stored.status()) || stored.text() == null) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        if (stored.consumedKey() != null && !answerKey.equals(stored.consumedKey())) throw new AppException(SpeakingErrorCode.EVENT_CONFLICT);
        jdbc.update("UPDATE speaking_transcriptions SET consumed_key=? WHERE id=?", answerKey, transcriptionId.toString());
        return trustedMode(requestedMode, stored.text(), text);
    }

    /** An edited STT result is text practice, not trusted acoustic evidence. */
    static String trustedMode(String requestedMode, String storedTranscript, String submitted) {
        return "VOICE".equals(requestedMode) && storedTranscript != null && storedTranscript.equals(submitted) ? "VOICE" : "TEXT";
    }

    public boolean active(UUID sessionId) {
        return count("SELECT COUNT(*) FROM speaking_transcriptions WHERE session_id=? AND status='PROCESSING' AND lease_until>?",
                sessionId.toString(), java.sql.Timestamp.from(Instant.now())) > 0;
    }

    private List<Stored> rows(UUID sessionId, String predicate, Object value) {
        // Predicate is a private constant from this class, never request input.
        return jdbc.query("SELECT id,claim_token,body_hash,status,lease_until,transcript,consumed_key FROM speaking_transcriptions WHERE session_id=? AND " + predicate,
                (rs, index) -> new Stored(UUID.fromString(rs.getString("id")), UUID.fromString(rs.getString("claim_token")), rs.getString("body_hash"),
                        rs.getString("status"), rs.getTimestamp("lease_until").toInstant(), rs.getString("transcript"), rs.getString("consumed_key")), sessionId.toString(), value);
    }

    private int count(String sql, Object... args) {
        Integer result = jdbc.queryForObject(sql, Integer.class, args);
        return result == null ? 0 : result;
    }

    private void live(String userId, UUID id) {
        var session = sessions.findByIdAndUserIdAndDeletedAtIsNull(id, userId)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SPEAKING_SESSION_NOT_FOUND));
        if (!"IN_PROGRESS".equals(session.getStatus()) || !"TURN_BASED".equals(session.getMode())) throw new AppException(SpeakingErrorCode.SESSION_NOT_STARTABLE);
        if (session.getDeadlineAt() != null && !session.getDeadlineAt().isAfter(Instant.now())) throw new AppException(SpeakingErrorCode.SESSION_EXPIRED);
    }

    private void lock(String userId) {
        com.example.tnenglish.speakingservice.usage.SpeakingAppLocks.acquire(
                jdbc, "speaking-user:" + userId, 5000, SpeakingErrorCode.AUTH_UNAVAILABLE);
    }
}
