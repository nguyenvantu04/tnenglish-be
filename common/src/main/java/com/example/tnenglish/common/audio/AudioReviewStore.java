package com.example.tnenglish.common.audio;

import org.springframework.jdbc.core.JdbcTemplate;

/** Per-module append-only approval history. Caller holds the lesson write lock in the same transaction. */
public final class AudioReviewStore {
    private final JdbcTemplate jdbc;
    public AudioReviewStore(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    public record Approval(String reviewer, String reviewedAt, String note) {}

    public Approval current(long lessonId, String reportToken) {
        if (reportToken == null) return null;
        var rows = jdbc.query("SELECT TOP(1) reviewer,reviewed_at,note FROM audio_quality_reviews "
                        + "WHERE lesson_id=? AND report_token=? AND revoked_at IS NULL ORDER BY id DESC",
                (rs, i) -> new Approval(rs.getString(1), rs.getObject(2, java.time.LocalDateTime.class).toInstant(java.time.ZoneOffset.UTC).toString(), rs.getString(3)),
                lessonId, reportToken);
        return rows.isEmpty() ? null : rows.getFirst();
    }

    public void invalidate(long lessonId) {
        jdbc.update("UPDATE audio_quality_reviews SET revoked_at=SYSUTCDATETIME() WHERE lesson_id=? AND revoked_at IS NULL", lessonId);
    }

    public Approval approve(long lessonId, String reportToken, String reportJson, String actor, String note) {
        if (actor == null || actor.isBlank() || actor.length() > 255) throw new IllegalStateException("Không xác định được người duyệt");
        invalidate(lessonId);
        jdbc.update("INSERT audio_quality_reviews(lesson_id,report_token,report_json,reviewer,note,reviewed_at) VALUES(?,?,?,?,?,SYSUTCDATETIME())",
                lessonId, reportToken, reportJson, actor, note.strip());
        return current(lessonId, reportToken);
    }
}
