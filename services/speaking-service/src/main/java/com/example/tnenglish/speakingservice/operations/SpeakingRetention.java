package com.example.tnenglish.speakingservice.operations;

import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.usage.SpeakingAppLocks;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

/** Bounded live-store retention; database backups require a separate operator retention policy. */
@Component
public class SpeakingRetention {
    private final JdbcTemplate jdbc;
    private final RuntimeSettingsService settings;
    private final SpeakingProperties properties;
    private final TransactionTemplate tx;

    public SpeakingRetention(JdbcTemplate jdbc, RuntimeSettingsService settings, SpeakingProperties properties,
                             PlatformTransactionManager transactions) {
        this.jdbc = jdbc;
        this.settings = settings;
        this.properties = properties;
        this.tx = new TransactionTemplate(transactions);
    }

    @Scheduled(initialDelay = 60000, fixedDelay = 3600000)
    public void purgeExpired() {
        Timestamp cutoff = Timestamp.from(Instant.now().minus(settings.retentionDays(), ChronoUnit.DAYS));
        List<String> candidates = jdbc.queryForList("""
                SELECT TOP (100) CONVERT(varchar(36),id) FROM speaking_sessions
                WHERE purged_at IS NULL AND (deleted_at IS NOT NULL OR
                    (status IN ('COMPLETED','SCORING_FAILED','CANCELLED','EXPIRED') AND COALESCE(finished_at,created_at)<?))
                ORDER BY created_at
                """, String.class, cutoff);
        for (String candidate : candidates) {
            UUID id = UUID.fromString(candidate);
            try {
                List<String> audioIds = tx.execute(status -> purgeOne(id, cutoff));
                if (audioIds != null) audioIds.forEach(this::removeAudio);
            } catch (RuntimeException ignored) {
                // A busy owner/failed transaction must not starve the remaining bounded batch; retry next run.
            }
        }
        // Also retries file removal after crash/IO failure; only known UUID names under the TTS directory.
        sweepAudio(cutoff.toInstant());
    }

    private List<String> purgeOne(UUID id, Timestamp cutoff) {
        List<String> owners = jdbc.queryForList("SELECT user_id FROM speaking_sessions WHERE id=?", String.class, id.toString());
        if (owners.isEmpty()) return List.of();
        SpeakingAppLocks.acquire(jdbc, "speaking-user:" + owners.getFirst(), 5000, SpeakingErrorCode.AUTH_UNAVAILABLE);
        int claimed = jdbc.update("""
                UPDATE speaking_sessions SET purged_at=SYSUTCDATETIME(),snapshot_json=N'{}',row_version=row_version+1
                WHERE id=? AND purged_at IS NULL AND (deleted_at IS NOT NULL OR
                    (status IN ('COMPLETED','SCORING_FAILED','CANCELLED','EXPIRED') AND COALESCE(finished_at,created_at)<?))
                """, id.toString(), cutoff);
        if (claimed != 1) return List.of();
        List<String> audioIds = jdbc.queryForList("SELECT CONVERT(varchar(36),id) FROM speaking_turns WHERE session_id=?", String.class, id.toString());
        jdbc.update("UPDATE speaking_turns SET raw_text=NULL,corrected_text=NULL,feedback_json=NULL WHERE session_id=?", id.toString());
        jdbc.update("DELETE FROM speaking_transcriptions WHERE session_id=?", id.toString());
        // Claim fencing on report completion checks purged_at; removing jobs makes in-flight deliveries no-ops.
        jdbc.update("DELETE FROM speaking_outbox WHERE session_id=?", id.toString());
        jdbc.update("DELETE FROM speaking_reports WHERE session_id=?", id.toString());
        jdbc.update("UPDATE speaking_connections SET resume_handle=NULL WHERE session_id=?", id.toString());
        return audioIds;
    }

    private Path audioDirectory() { return Path.of(properties.uploadDir(), "tts").toAbsolutePath().normalize(); }

    private void removeAudio(String id) {
        try {
            UUID.fromString(id);
            Path directory = audioDirectory();
            if (Files.isSymbolicLink(directory)) return;
            Path file = directory.resolve(id + ".mp3");
            if (!Files.isSymbolicLink(file)) Files.deleteIfExists(file);
        } catch (IllegalArgumentException | IOException ignored) { /* Retried on the next sweep. */ }
    }

    private void sweepAudio(Instant cutoff) {
        Path directory = audioDirectory();
        if (!Files.isDirectory(directory, LinkOption.NOFOLLOW_LINKS)) return;
        try (var files = Files.list(directory)) {
            files.limit(5000).filter(path -> !Files.isSymbolicLink(path))
                    .filter(path -> path.getFileName().toString().matches("[0-9a-fA-F-]{36}\\.mp3"))
                    .forEach(path -> {
                        String name = path.getFileName().toString();
                        String turnId = name.substring(0, 36);
                        try {
                            UUID.fromString(turnId);
                            Integer retained = jdbc.queryForObject("""
                                    SELECT COUNT(*) FROM speaking_turns t JOIN speaking_sessions s ON s.id=t.session_id
                                    WHERE t.id=? AND s.purged_at IS NULL AND s.deleted_at IS NULL AND t.raw_text IS NOT NULL
                                    """, Integer.class, turnId);
                            if (Integer.valueOf(0).equals(retained)
                                    || Files.getLastModifiedTime(path, LinkOption.NOFOLLOW_LINKS).toInstant().isBefore(cutoff)) {
                                Files.deleteIfExists(path);
                            }
                        } catch (IllegalArgumentException | IOException ignored) { /* Retry later. */ }
                    });
        } catch (IOException ignored) { /* Missing/unavailable cache must not prevent database retention. */ }
    }
}
