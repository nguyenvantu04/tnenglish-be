package com.example.tnenglish.speakingservice.session;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.usage.ProviderBudget;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.HexFormat;
import java.util.UUID;

/** Mỗi method tự commit. Không giữ khóa trong lúc gọi provider. */
@Service
public class AnswerTransactions {
    private final SessionRepository sessions;
    private final TurnRepository turns;
    private final ProviderBudget budget;
    private final JdbcTemplate jdbc;
    private final AnswerClaimRepository claims;
    private final TranscriptionTransactions transcriptions;

    public AnswerTransactions(SessionRepository sessions, TurnRepository turns, ProviderBudget budget, JdbcTemplate jdbc, AnswerClaimRepository claims, TranscriptionTransactions transcriptions) {
        this.sessions = sessions;
        this.turns = turns;
        this.budget = budget;
        this.jdbc = jdbc;
        this.claims = claims;
        this.transcriptions = transcriptions;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public AnswerClaim claim(String userId, UUID sessionId, int expectedVersion, String key, String mode, String text, UUID transcriptionId) {
        lock(userId);
        SessionEntity session = sessions.findByIdAndUserIdAndDeletedAtIsNull(sessionId, userId)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SPEAKING_SESSION_NOT_FOUND));
        if (!"IN_PROGRESS".equals(session.getStatus()) || !"TURN_BASED".equals(session.getMode())) {
            throw new AppException(SpeakingErrorCode.SESSION_NOT_STARTABLE);
        }
        String hash = hash(mode + "|" + text + (transcriptionId == null ? "" : "|" + transcriptionId));
        var existing = claims.findBySessionIdAndRequestKey(sessionId, key);
        if (existing.isPresent()) return replayClaim(session, existing.get(), hash);
        if (claims.findBySessionIdAndStatus(sessionId, "PROCESSING").filter(item -> item.getLeaseUntil().isAfter(Instant.now())).isPresent()) {
            throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        }
        var replay = turns.findBySessionIdAndRequestKey(sessionId, key);
        if (replay.isPresent()) return replay(session, replay.get(), mode, text);
        boolean waiting = turns.findBySessionIdOrderByTurnOrderAsc(sessionId).stream()
                .reduce((first, second) -> second)
                .filter(turn -> "USER".equals(turn.getRole()) && turn.getRequestKey() != null)
                .isPresent();
        if (waiting) throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        if (session.getDeadlineAt() != null && session.getDeadlineAt().isBefore(Instant.now())) {
            throw new AppException(SpeakingErrorCode.SESSION_EXPIRED);
        }
        if (turns.countBySessionId(sessionId) >= 24) throw new AppException(SpeakingErrorCode.QUOTA_EXCEEDED);
        if (expectedVersion != session.getConversationVersion()) throw new AppException(SpeakingErrorCode.ANSWER_OUT_OF_SEQUENCE);
        String trustedMode = transcriptions.consume(sessionId, transcriptionId, key, mode, text);
        TurnEntity turn = new TurnEntity();
        turn.setId(UUID.randomUUID());
        turn.setSessionId(sessionId);
        turn.setTurnOrder(turns.countBySessionId(sessionId) + 1);
        turn.setRole("USER");
        turn.setInputMode(trustedMode);
        turn.setRawText(text);
        turn.setRequestKey(key);
        turn.setCreatedAt(Instant.now());
        turns.saveAndFlush(turn);
        AnswerClaimEntity claim = new AnswerClaimEntity();
        claim.setId(UUID.randomUUID());
        claim.setSessionId(sessionId);
        claim.setRequestKey(key);
        claim.setBodyHash(hash);
        claim.setStatus("PROCESSING");
        claim.setClaimToken(UUID.randomUUID());
        claim.setLeaseUntil(Instant.now().plusSeconds(90));
        claim.setUserTurnId(turn.getId());
        claim.setCreatedAt(Instant.now());
        claims.saveAndFlush(claim);
        return new AnswerClaim(claim.getId(), claim.getClaimToken(), turn.getId(), turn.getTurnOrder(), false, "", null, session.getConversationVersion());
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public AnswerClaim persist(String userId, UUID sessionId, AnswerClaim claim, String reply, String feedbackJson) {
        lock(userId);
        SessionEntity session = sessions.findByIdAndUserIdAndDeletedAtIsNull(sessionId, userId)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SPEAKING_SESSION_NOT_FOUND));
        if (!"IN_PROGRESS".equals(session.getStatus()) || session.getConversationVersion() != claim.conversationVersion()
                || (session.getDeadlineAt() != null && session.getDeadlineAt().isBefore(Instant.now()))) {
            throw new AppException(SpeakingErrorCode.ANSWER_OUT_OF_SEQUENCE);
        }
        TurnEntity pending = turns.findById(claim.userTurnId())
                .filter(turn -> sessionId.equals(turn.getSessionId()) && "USER".equals(turn.getRole()) && turn.getRequestKey() != null)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.TURN_PROCESSING));
        boolean last = turns.findBySessionIdOrderByTurnOrderAsc(sessionId).stream().mapToInt(TurnEntity::getTurnOrder).max().orElse(0) == pending.getTurnOrder();
        if (!last) throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        TurnEntity assistant = new TurnEntity();
        assistant.setId(UUID.randomUUID());
        assistant.setSessionId(sessionId);
        assistant.setTurnOrder(pending.getTurnOrder() + 1);
        assistant.setRole("ASSISTANT");
        assistant.setInputMode("TEXT");
        assistant.setRawText(reply);
        assistant.setFeedbackJson(feedbackJson);
        assistant.setCreatedAt(Instant.now());
        turns.saveAndFlush(assistant);
        AnswerClaimEntity stored = claims.findById(claim.id()).filter(item -> claim.token().equals(item.getClaimToken()))
                .orElseThrow(() -> new AppException(SpeakingErrorCode.TURN_PROCESSING));
        if (!sessionId.equals(stored.getSessionId()) || !pending.getId().equals(stored.getUserTurnId())
                || !pending.getRequestKey().equals(stored.getRequestKey())
                || !"PROCESSING".equals(stored.getStatus()) || !stored.getLeaseUntil().isAfter(Instant.now())) {
            throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        }
        stored.setStatus("SUCCEEDED");
        stored.setAssistantTurnId(assistant.getId());
        stored.setResponseVersion(session.getConversationVersion() + 1);
        claims.save(stored);
        jdbc.update("UPDATE speaking_sessions SET conversation_version = conversation_version + 1, row_version = row_version + 1 WHERE id=?", sessionId.toString());
        Integer version = jdbc.queryForObject("SELECT conversation_version FROM speaking_sessions WHERE id=?", Integer.class, sessionId.toString());
        return new AnswerClaim(claim.id(), claim.token(), claim.userTurnId(), claim.order(), false, reply, assistant.getId(), version == null ? claim.conversationVersion() + 1 : version);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void release(UUID claimId, UUID token, UUID turnId) {
        if (claimId == null || token == null || turnId == null) return;
        var owners = jdbc.queryForList("SELECT s.user_id FROM speaking_sessions s JOIN speaking_answer_claims c ON c.session_id=s.id WHERE c.id=?", String.class, claimId.toString());
        if (owners.isEmpty()) return;
        lock(owners.getFirst());
        AnswerClaimEntity stored = claims.findById(claimId)
                .filter(item -> token.equals(item.getClaimToken()) && turnId.equals(item.getUserTurnId())
                        && "PROCESSING".equals(item.getStatus())).orElse(null);
        if (stored == null) return;
        boolean answered = turns.findBySessionIdOrderByTurnOrderAsc(stored.getSessionId()).stream()
                .anyMatch(turn -> "ASSISTANT".equals(turn.getRole())
                        && stored.getAssistantTurnId() != null && stored.getAssistantTurnId().equals(turn.getId()));
        if (answered) return;
        stored.setStatus("FAILED");
        claims.save(stored);
        turns.findById(turnId).filter(turn -> stored.getSessionId().equals(turn.getSessionId())
                && "USER".equals(turn.getRole()) && stored.getRequestKey().equals(turn.getRequestKey()))
                .ifPresent(turn -> {
                    turn.setRequestKey(null);
                    turns.save(turn);
                });
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void recoverExpired(String userId, UUID sessionId) {
        lock(userId);
        if (sessions.findByIdAndUserIdAndDeletedAtIsNull(sessionId, userId).isEmpty()) return;
        claims.findBySessionIdAndStatus(sessionId, "PROCESSING")
                .filter(item -> item.getLeaseUntil().isBefore(Instant.now()))
                .ifPresent(item -> {
                    item.setStatus("FAILED");
                    claims.save(item);
                    if (item.getUserTurnId() != null) {
                        turns.findById(item.getUserTurnId()).ifPresent(turn -> {
                            turn.setRequestKey(null);
                            turns.save(turn);
                        });
                    }
                });
    }

    private AnswerClaim replayClaim(SessionEntity session, AnswerClaimEntity claim, String hash) {
        if (!hash.equals(claim.getBodyHash())) throw new AppException(SpeakingErrorCode.EVENT_CONFLICT);
        if ("PROCESSING".equals(claim.getStatus()) && claim.getLeaseUntil().isAfter(Instant.now())) {
            throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        }
        if ("FAILED".equals(claim.getStatus())) {
            // Trả kết quả ra ngoài transaction trước khi controller báo conflict để giữ recovery đã commit.
            return new AnswerClaim(claim.getId(), claim.getClaimToken(), claim.getUserTurnId(), 0, true, "", null, session.getConversationVersion());
        }
        if (claim.getAssistantTurnId() == null) throw new AppException(SpeakingErrorCode.TURN_PROCESSING);
        TurnEntity assistant = turns.findById(claim.getAssistantTurnId()).orElseThrow(() -> new AppException(SpeakingErrorCode.TURN_PROCESSING));
        return new AnswerClaim(claim.getId(), claim.getClaimToken(), claim.getUserTurnId(), 0, true, assistant.getRawText() == null ? "" : assistant.getRawText(), assistant.getId(), claim.getResponseVersion() == null ? session.getConversationVersion() : claim.getResponseVersion());
    }

    private static String hash(String value) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8))); }
        catch (Exception ex) { throw new IllegalStateException(ex); }
    }

    private AnswerClaim replay(SessionEntity session, TurnEntity prior, String mode, String text) {
        // A VOICE request may have been downgraded to TEXT when its stored STT transcript was edited.
        boolean sameMode = mode.equals(prior.getInputMode()) || ("VOICE".equals(mode) && "TEXT".equals(prior.getInputMode()));
        if (!text.equals(prior.getRawText()) || !sameMode) {
            throw new AppException(SpeakingErrorCode.EVENT_CONFLICT);
        }
        TurnEntity assistant = turns.findBySessionIdOrderByTurnOrderAsc(session.getId()).stream()
                .filter(turn -> turn.getTurnOrder() == prior.getTurnOrder() + 1 && "ASSISTANT".equals(turn.getRole()))
                .findFirst().orElseThrow(() -> new AppException(SpeakingErrorCode.TURN_PROCESSING));
        return new AnswerClaim(null, null, prior.getId(), prior.getTurnOrder(), true, assistant.getRawText() == null ? "" : assistant.getRawText(),
                assistant.getId(), session.getConversationVersion());
    }

    private void lock(String userId) {
        com.example.tnenglish.speakingservice.usage.SpeakingAppLocks.acquire(
                jdbc, "speaking-user:" + userId, 5000, SpeakingErrorCode.AUTH_UNAVAILABLE);
    }
}
