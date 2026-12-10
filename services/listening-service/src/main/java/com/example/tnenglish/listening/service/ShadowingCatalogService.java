package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.util.ShadowingWordTimings;

import com.example.tnenglish.mediacore.MediaAudioPipeline;
import com.example.tnenglish.mediacore.MediaSentence;
import com.example.tnenglish.listening.dto.DictationSentenceClientDto;
import com.example.tnenglish.listening.service.ShadowingModuleTopics;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.net.URI;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.*;

/** Owns lesson editing, auto-import persistence, publication and authoritative scoring transcripts in the Shadowing database. */
@Service
public class ShadowingCatalogService {
    private final JdbcTemplate jdbc;
    private final ShadowingModuleTopics topics;
    private final ObjectMapper mapper;
    private final ShadowingAudioQualityService audioQuality;

    public ShadowingCatalogService(@org.springframework.beans.factory.annotation.Qualifier("shadowingJdbc") JdbcTemplate jdbc, ShadowingModuleTopics topics, ObjectMapper mapper, ShadowingAudioQualityService audioQuality) {
        this.jdbc = jdbc;
        this.topics = topics;
        this.mapper = mapper;
        this.audioQuality = audioQuality;
    }

    public record SentenceDraft(Long id, Double startTime, Double endTime, String transcript) {}
    public record Draft(String title, String description, String youtubeUrl, String audioUrl,
                        String thumbnailUrl, String level, Long topicId, Long expectedVersion, List<SentenceDraft> sentences) {}
    public record Status(String status, Long expectedVersion) {}
    public record Sentence(long id, int orderIndex, double startTime, double endTime, String audioUrl, String transcript,
                           int wordCount, List<ShadowingWordTimings.Timing> wordTimings, Instant createdAt) {}
    public record Lesson(long id, String title, String description, String youtubeUrl, String audioUrl, String thumbnailUrl,
                         String level, String status, String errorMessage, Long topicId, long contentVersion, int sentenceCount,
                         List<Sentence> sentences, Instant createdAt, Instant updatedAt) {}
    public record Page<T>(List<T> items, int page, int size, long totalElements, int totalPages, boolean hasNext, boolean hasPrevious) {}

    @Transactional(transactionManager = "shadowingTransactions", readOnly = true)
    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30, condition = "!#p0")
    public Page<Lesson> list(boolean admin, String keyword, Long topicId, int page, int size) {
        bounds(page, size);
        String term = keyword == null ? "" : keyword.strip();
        if (term.length() > 100 || (topicId != null && topicId <= 0)) throw bad("Tham số tìm kiếm không hợp lệ");
        String where = " WHERE (?=1 OR l.status='PUBLISHED') AND (?='' OR CHARINDEX(?,l.title)>0) AND (? IS NULL OR l.topic_id=?)";
        long count = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM shadowing.shadowing_lessons l" + where, Long.class, admin ? 1 : 0, term, term, topicId, topicId);
        var rows = jdbc.query("SELECT l.*,(SELECT COUNT(*) FROM shadowing.shadowing_sentences s WHERE s.lesson_id=l.id AND s.archived=0) sentence_count FROM shadowing.shadowing_lessons l"
                        + where + " ORDER BY l.updated_at DESC,l.id DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY", this::lesson,
                admin ? 1 : 0, term, term, topicId, topicId, (long) page * size, size);
        return page(rows, page, size, count);
    }

    @Transactional(transactionManager = "shadowingTransactions", readOnly = true)
    public Lesson get(long id, boolean admin) {
        var rows = jdbc.query("SELECT l.*,(SELECT COUNT(*) FROM shadowing.shadowing_sentences s WHERE s.lesson_id=l.id AND s.archived=0) sentence_count FROM shadowing.shadowing_lessons l WHERE l.id=?"
                + (admin ? "" : " AND l.status='PUBLISHED'"), this::lesson, id);
        if (rows.isEmpty()) throw missing();
        Lesson l = rows.getFirst();
        var sentences = jdbc.query("SELECT * FROM shadowing.shadowing_sentences WHERE lesson_id=? AND archived=0 ORDER BY order_index,id", this::sentence, id);
        return new Lesson(l.id(), l.title(), l.description(), l.youtubeUrl(), l.audioUrl(), l.thumbnailUrl(), l.level(), l.status(),
                l.errorMessage(), l.topicId(), l.contentVersion(), sentences.size(), sentences, l.createdAt(), l.updatedAt());
    }

    @Transactional(transactionManager = "shadowingTransactions", readOnly = true)
    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30)
    public Page<Map<String, Object>> publicTopics(int page, int size) {
        bounds(page, size);
        String from = " FROM shadowing.module_topics t WHERE EXISTS(SELECT 1 FROM shadowing.shadowing_lessons l WHERE l.topic_id=t.id AND l.status='PUBLISHED')";
        long count = jdbc.queryForObject("SELECT COUNT_BIG(*)" + from, Long.class);
        var rows = jdbc.query("SELECT t.id,t.name,t.slug,t.is_active" + from + " ORDER BY t.name,t.id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY",
                (rs, i) -> {
                    Map<String, Object> value = new LinkedHashMap<>();
                    value.put("id", rs.getLong("id"));
                    value.put("name", rs.getString("name"));
                    value.put("slug", rs.getString("slug"));
                    value.put("active", rs.getBoolean("is_active"));
                    return value;
                }, (long) page * size, size);
        return page(rows, page, size, count);
    }

    @Transactional("shadowingTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public Lesson save(Long id, Draft draft, String actor) {
        validate(draft);
        String normalizedYoutube = clean(draft.youtubeUrl());
        String normalizedAudio = clean(draft.audioUrl());
        String normalizedThumb = clean(draft.thumbnailUrl());
        boolean mediaUnchanged = true;
        String originalContent = null;
        if (id == null) {
            if (draft.topicId() != null) topics.store().validate(List.of(draft.topicId()));
            id = jdbc.queryForObject(
                    "INSERT shadowing.shadowing_lessons(title,description,youtube_url,audio_url,thumbnail_url,level,status,error_message,topic_id,content_version,created_at,updated_at) "
                            + "OUTPUT inserted.id VALUES(?,?,?,?,?,?,'DRAFT',NULL,?,0,SYSUTCDATETIME(),SYSUTCDATETIME())",
                    Long.class, draft.title().strip(), clean(draft.description()), normalizedYoutube, normalizedAudio, normalizedThumb, clean(draft.level()), draft.topicId());
        } else {
            lock(id, draft.expectedVersion());
            originalContent = audioQuality.contentFingerprint(id);
            Lesson before = get(id, true);
            mediaUnchanged = Objects.equals(before.audioUrl(), normalizedAudio)
                    && Objects.equals(before.youtubeUrl(), normalizedYoutube);
            if ("ARCHIVED".equals(before.status())) throw conflict("Khôi phục bài lưu trữ về bản nháp trước khi sửa");
            if ("PROCESSING".equals(before.status())) throw conflict("Bài đang xử lý nền, vui lòng đợi hoàn tất trước khi sửa");
            if ("PUBLISHED".equals(before.status())) throw conflict("Ngừng xuất bản trước khi biên tập nội dung");
            if (draft.topicId() != null && !Objects.equals(draft.topicId(), before.topicId())) {
                topics.store().validate(List.of(draft.topicId()));
            }
            if (!mediaUnchanged) {
                // A different YouTube source also invalidates the report even if the old audio file remains.
                jdbc.update("UPDATE shadowing.shadowing_lessons SET audio_quality_report=NULL WHERE id=?", id);
            }
            String nextStatus = "FAILED".equals(before.status()) ? "DRAFT" : before.status();
            jdbc.update(
                    "UPDATE shadowing.shadowing_lessons SET title=?,description=?,youtube_url=?,audio_url=?,thumbnail_url=?,level=?,status=?,error_message=NULL,topic_id=?,content_version=content_version+1,updated_at=SYSUTCDATETIME() WHERE id=?",
                    draft.title().strip(), clean(draft.description()), normalizedYoutube, normalizedAudio, normalizedThumb, clean(draft.level()), nextStatus, draft.topicId(), id);
        }
        Lesson metadata = get(id, true);
        List<StoredSentence> previous = jdbc.query(
                "SELECT id,transcript,start_time,end_time,word_timings FROM shadowing.shadowing_sentences WHERE lesson_id=? AND archived=0",
                (rs, i) -> new StoredSentence(rs.getLong("id"), rs.getString("transcript"),
                        rs.getDouble("start_time"), rs.getDouble("end_time"), rs.getString("word_timings")), id);
        Map<Long, StoredSentence> byId = new HashMap<>();
        previous.forEach(s -> byId.put(s.id(), s));
        Set<Long> used = new HashSet<>();
        // Never delete a sentence: old attempt IDs/transcripts/timings remain addressable after edits.
        jdbc.update("UPDATE shadowing.shadowing_sentences SET archived=1 WHERE lesson_id=? AND archived=0", id);
        var updates=new java.util.ArrayList<Object[]>();
        var inserts=new java.util.ArrayList<Object[]>();
        int order = 0;
        for (SentenceDraft s : draft.sentences()) {
            StoredSentence old = s.id() == null ? null : byId.get(s.id());
            if (s.id() != null && (old == null || !used.add(s.id()))) throw bad("ID câu không hợp lệ hoặc bị trùng");
            boolean same = old != null && old.transcript().equals(s.transcript().strip()) && old.start() == s.startTime() && old.end() == s.endTime();
            // Even unchanged text gets a new ID if media changed, retaining historical meaning of the old ID,
            // while preserving word_timings when timing & transcript are identical.
            if (same && mediaUnchanged) {
                updates.add(new Object[]{order,old.id()});
            } else {
                String preservedWordTimings = same && mediaUnchanged ? old.wordTimings() : null;
                inserts.add(new Object[]{id,order,s.startTime(),s.endTime(),metadata.audioUrl(),s.transcript().strip(),preservedWordTimings});
            }
            order++;
        }
        jdbc.batchUpdate("UPDATE shadowing.shadowing_sentences SET archived=0,order_index=? WHERE id=?",updates);
        jdbc.batchUpdate("INSERT shadowing.shadowing_sentences(lesson_id,order_index,start_time,end_time,audio_url,transcript,word_timings,archived,created_at) VALUES(?,?,?,?,?,?,?,0,SYSUTCDATETIME())",inserts);
        // Keep approval for no-op/metadata saves, revoke when certified content or media changes.
        if (originalContent != null && (!mediaUnchanged || !originalContent.equals(audioQuality.contentFingerprint(id)))) {
            new com.example.tnenglish.common.audio.AudioReviewStore(jdbc, "shadowing").invalidate(id);
        }
        audit(id, actor, "SAVE", metadata.contentVersion());
        return get(id, true);
    }

    @Transactional("shadowingTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public Lesson createProcessingLesson(String title, String youtubeUrl, String level, Long topicId, String actor) {
        if (title == null || title.isBlank() || title.strip().length() > 255) {
            throw bad("Tiêu đề bài học không hợp lệ (tối đa 255 ký tự)");
        }
        String cleanLevel = clean(level);
        if (cleanLevel != null && !Set.of("A1", "A2", "B1", "B2", "C1", "C2").contains(cleanLevel)) {
            throw bad("Trình độ không hợp lệ (chấp nhận A1–C2)");
        }
        String cleanYoutube = clean(youtubeUrl);
        if (cleanYoutube != null) {
            validateYoutubeUrl(cleanYoutube);
        }
        if (topicId != null) {
            if (topicId <= 0) throw bad("Danh mục không hợp lệ");
            topics.store().validate(List.of(topicId));
        }
        Long id = jdbc.queryForObject(
                "INSERT shadowing.shadowing_lessons(title,description,youtube_url,audio_url,thumbnail_url,level,status,error_message,topic_id,content_version,created_at,updated_at) "
                        + "OUTPUT inserted.id VALUES(?,NULL,?,NULL,NULL,?,'PROCESSING',NULL,?,0,SYSUTCDATETIME(),SYSUTCDATETIME())",
                Long.class, title.strip(), cleanYoutube, cleanLevel, topicId);
        audit(id, actor, "IMPORT_START", 0);
        return get(id, true);
    }

    @Transactional("shadowingTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public void completeImportedLesson(long id, String audioUrl, String thumbnailUrl, List<MediaSentence> sentences, String actor) {
        completeImportedLesson(id,audioUrl,thumbnailUrl,sentences,actor,null);
    }

    @Transactional("shadowingTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public void completeImportedLesson(
            long id, String audioUrl, String thumbnailUrl, List<MediaSentence> sentences, String actor,
            com.example.tnenglish.mediacore.AudioBoundaryQuality.Report quality
    ) {
        var rows = jdbc.query("SELECT status,content_version FROM shadowing.shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=?",
                (rs, i) -> Map.entry(rs.getString(1), rs.getLong(2)), id);
        if (rows.isEmpty()) return;
        String currentStatus = rows.getFirst().getKey();
        long version = rows.getFirst().getValue();
        if (!"PROCESSING".equals(currentStatus)) {
            return;
        }

        jdbc.update(
                "UPDATE shadowing.shadowing_lessons SET audio_url=?,thumbnail_url=?,status='DRAFT',error_message=NULL,content_version=content_version+1,updated_at=SYSUTCDATETIME() WHERE id=?",
                clean(audioUrl), clean(thumbnailUrl), id);
        jdbc.update("UPDATE shadowing.shadowing_sentences SET archived=1 WHERE lesson_id=? AND archived=0", id);

        var sentenceRows=new java.util.ArrayList<Object[]>();
        int order = 0;
        if (sentences != null) {
            for (MediaSentence s : sentences) {
                if (s == null || s.transcript() == null || s.transcript().isBlank() || !(s.endTime() > s.startTime())) {
                    continue;
                }
                String wordTimingsJson = serializeWordTimings(s.wordTimings());
                sentenceRows.add(new Object[]{id,order++,Math.max(0.0,s.startTime()),s.endTime(),clean(audioUrl),s.transcript().strip(),wordTimingsJson});
            }
        }
        jdbc.batchUpdate("INSERT shadowing.shadowing_sentences(lesson_id,order_index,start_time,end_time,audio_url,transcript,word_timings,archived,created_at) VALUES(?,?,?,?,?,?,?,0,SYSUTCDATETIME())",sentenceRows);
        jdbc.update("UPDATE shadowing.shadowing_lessons SET audio_quality_report=? WHERE id=?",
                quality == null ? "{\"status\":\"NEEDS_REVIEW\"}" : com.example.tnenglish.mediacore.AudioBoundaryQuality.toJson(quality), id);
        audit(id, actor == null || actor.isBlank() ? "system-import" : actor, "IMPORT_COMPLETED", version + 1);
    }

    @Transactional("shadowingTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public void failImportedLesson(long id, String errorMessage, String actor) {
        var rows = jdbc.query("SELECT status,content_version FROM shadowing.shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=?",
                (rs, i) -> Map.entry(rs.getString(1), rs.getLong(2)), id);
        if (rows.isEmpty()) return;
        if (!"PROCESSING".equals(rows.getFirst().getKey())) return;
        long version = rows.getFirst().getValue();
        String safeError = errorMessage == null || errorMessage.isBlank()
                ? "Xử lý media thất bại"
                : (errorMessage.length() > 500 ? errorMessage.substring(0, 500) : errorMessage);
        jdbc.update(
                "UPDATE shadowing.shadowing_lessons SET status='FAILED',error_message=?,content_version=content_version+1,updated_at=SYSUTCDATETIME() WHERE id=?",
                safeError, id);
        audit(id, actor == null || actor.isBlank() ? "system-import" : actor, "IMPORT_FAILED", version + 1);
    }

    @Transactional("shadowingTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public Lesson status(long id, Status request, String actor) {
        if (request == null || request.expectedVersion() == null
                || !Set.of("DRAFT", "PUBLISHED", "ARCHIVED").contains(Objects.toString(request.status(), ""))) {
            throw bad("Trạng thái bài học không hợp lệ");
        }
        lock(id, request.expectedVersion());
        Lesson lesson = get(id, true);
        if ("PROCESSING".equals(lesson.status())) {
            throw conflict("Bài đang xử lý nền, chưa thể đổi trạng thái");
        }
        if ("PUBLISHED".equals(request.status())) {
            if (lesson.topicId() == null || lesson.sentences().isEmpty()
                    || (lesson.audioUrl() == null && lesson.youtubeUrl() == null)) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                        "Cần có danh mục, nguồn audio/YouTube và ít nhất 1 câu trước khi xuất bản");
            }
            topics.store().validate(List.of(lesson.topicId()));
            audioQuality.requirePublishable(id);
        }
        jdbc.update(
                "UPDATE shadowing.shadowing_lessons SET status=?,error_message=CASE WHEN ?='DRAFT' THEN NULL ELSE error_message END,content_version=content_version+1,updated_at=SYSUTCDATETIME() WHERE id=?",
                request.status(), request.status(), id);
        audit(id, actor, request.status(), lesson.contentVersion() + 1);
        return get(id, true);
    }

    /** Scoring uses local, current, published content only; caller cannot substitute lesson IDs or transcripts. */
    @Transactional(transactionManager = "shadowingTransactions", readOnly = true)
    public DictationSentenceClientDto scoringSentence(long id) {
        var rows = jdbc.query("SELECT s.*,l.status lesson_status FROM shadowing.shadowing_sentences s JOIN shadowing.shadowing_lessons l ON l.id=s.lesson_id WHERE s.id=? AND s.archived=0",
                (rs, i) -> new DictationSentenceClientDto(rs.getLong("id"), rs.getLong("lesson_id"), rs.getInt("order_index"), rs.getDouble("start_time"), rs.getDouble("end_time"), rs.getString("transcript"), rs.getString("lesson_status")), id);
        if (rows.isEmpty()) throw missing();
        return rows.getFirst();
    }

    private String serializeWordTimings(List<com.example.tnenglish.mediacore.MediaWordTiming> timings) {
        if (timings == null || timings.isEmpty()) return null;
        try {
            return mapper.writeValueAsString(timings);
        } catch (Exception e) {
            return null;
        }
    }

    private void lock(long id, Long version) {
        var rows = jdbc.query("SELECT content_version FROM shadowing.shadowing_lessons WITH(UPDLOCK,HOLDLOCK) WHERE id=?", (rs, i) -> rs.getLong(1), id);
        if (rows.isEmpty()) throw missing();
        if (version == null || version < 0 || rows.getFirst().longValue() != version) {
            throw conflict("Nội dung đã thay đổi; tải lại trước khi sửa");
        }
    }

    private Lesson lesson(ResultSet rs, int index) throws SQLException {
        return new Lesson(
                rs.getLong("id"),
                rs.getString("title"),
                rs.getString("description"),
                rs.getString("youtube_url"),
                rs.getString("audio_url"),
                rs.getString("thumbnail_url"),
                rs.getString("level"),
                rs.getString("status"),
                rs.getString("error_message"),
                rs.getObject("topic_id", Long.class),
                rs.getLong("content_version"),
                rs.getInt("sentence_count"),
                null,
                instant(rs, "created_at"),
                instant(rs, "updated_at"));
    }

    private Sentence sentence(ResultSet rs, int index) throws SQLException {
        String transcript = rs.getString("transcript");
        return new Sentence(
                rs.getLong("id"),
                rs.getInt("order_index"),
                rs.getDouble("start_time"),
                rs.getDouble("end_time"),
                rs.getString("audio_url"),
                transcript,
                ShadowingWordTimings.words(transcript).size(),
                ShadowingWordTimings.expand(transcript, rs.getString("word_timings"), mapper),
                instant(rs, "created_at"));
    }

    private void audit(long id, String actor, String action, long version) {
        if (actor == null || actor.isBlank() || actor.length() > 200) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
        jdbc.update("INSERT shadowing.shadowing_catalog_audit(lesson_id,actor,action,content_version,created_at) VALUES(?,?,?,?,SYSUTCDATETIME())", id, actor, action, version);
    }

    private static void validate(Draft d) {
        if (d == null || d.title() == null || d.title().isBlank() || d.title().strip().length() > 255) {
            throw bad("Tiêu đề bài học là bắt buộc (tối đa 255 ký tự)");
        }
        if (d.description() != null && d.description().length() > 1000) {
            throw bad("Mô tả tối đa 1000 ký tự");
        }
        if (d.expectedVersion() == null || d.expectedVersion() < 0) {
            throw bad("Thiếu phiên bản dữ liệu (expectedVersion)");
        }
        if (d.level() != null && !d.level().isBlank() && !Set.of("A1", "A2", "B1", "B2", "C1", "C2").contains(d.level().strip())) {
            throw bad("Trình độ không hợp lệ (chấp nhận A1–C2)");
        }
        if (d.topicId() != null && d.topicId() <= 0) {
            throw bad("Danh mục không hợp lệ");
        }
        if (d.sentences() == null || d.sentences().size() > 500) {
            throw bad("Danh sách câu không hợp lệ (tối đa 500 câu)");
        }
        media(d.audioUrl());
        media(d.thumbnailUrl());
        String yt = clean(d.youtubeUrl());
        if (yt != null) {
            validateYoutubeUrl(yt);
        }
        for (SentenceDraft s : d.sentences()) {
            if (s == null || s.startTime() == null || s.endTime() == null
                    || !Double.isFinite(s.startTime()) || !Double.isFinite(s.endTime())
                    || s.startTime() < 0 || s.endTime() <= s.startTime() || s.endTime() > 86400
                    || s.transcript() == null || s.transcript().isBlank() || s.transcript().strip().length() > 2000) {
                throw bad("Mốc thời gian hoặc nội dung câu không hợp lệ (bắt đầu >= 0, kết thúc > bắt đầu)");
            }
        }
    }

    public static void validateYoutubeUrl(String raw) {
        String trimmed = raw == null ? "" : raw.strip();
        if (trimmed.length() > 500 || trimmed.chars().anyMatch(Character::isISOControl)) {
            throw bad("URL YouTube không hợp lệ");
        }
        if (!MediaAudioPipeline.isValidYoutubeUrl(trimmed)) {
            throw bad("URL YouTube phải trỏ tới video hợp lệ (youtube.com/watch?v=..., youtu.be/..., /shorts/...)");
        }
        if (trimmed.startsWith("http://") || trimmed.startsWith("https://")) {
            try {
                URI u = URI.create(trimmed);
                String host = u.getHost() == null ? "" : u.getHost().toLowerCase(Locale.ROOT);
                if (!Set.of("youtube.com", "www.youtube.com", "youtu.be", "m.youtube.com").contains(host)
                        || u.getUserInfo() != null || u.getPort() != -1) {
                    throw bad("URL YouTube không hợp lệ");
                }
            } catch (IllegalArgumentException ex) {
                throw bad("URL YouTube không hợp lệ");
            }
        }
    }

    static void media(String value) {
        if (value == null || value.isBlank()) return;
        String trimmed = value.strip();
        if (trimmed.length() > 500 || trimmed.contains("\\") || trimmed.chars().anyMatch(Character::isISOControl)) {
            throw bad("Đường dẫn media không hợp lệ");
        }
        if (trimmed.matches("/shadowing/catalog-media/[A-Za-z0-9/_-]+\\.(mp3|wav|m4a|ogg|webm|png|jpg|jpeg|webp)") && !trimmed.contains("..")) {
            return;
        }
        try {
            URI uri = URI.create(trimmed);
            String host = uri.getHost() == null ? null : uri.getHost().toLowerCase(Locale.ROOT);
            if (!"https".equalsIgnoreCase(uri.getScheme()) || uri.getUserInfo() != null || uri.getPort() != -1
                    || host == null || !host.contains(".") || host.matches("[0-9.]+") || host.contains(":")
                    || host.endsWith(".local") || host.endsWith(".internal") || host.equals("localhost") || host.endsWith(".localhost")) {
                throw bad("Đường dẫn media phải là file nội bộ hoặc link HTTPS công khai hợp lệ");
            }
        } catch (IllegalArgumentException ex) {
            throw bad("Đường dẫn media không hợp lệ");
        }
    }

    private record StoredSentence(long id, String transcript, double start, double end, String wordTimings) {}
    private static Instant instant(ResultSet rs, String column) throws SQLException { return rs.getObject(column, java.time.OffsetDateTime.class).toInstant(); }
    private static String clean(String value) { return value == null || value.isBlank() ? null : value.strip(); }
    private static void bounds(int page, int size) { if (page < 0 || size < 1 || size > 100 || (long) page * size > Integer.MAX_VALUE) throw bad("Tham số phân trang không hợp lệ"); }
    private static <T> Page<T> page(List<T> rows, int page, int size, long count) { int pages = Math.toIntExact((count + size - 1) / size); return new Page<>(rows, page, size, count, pages, page + 1 < pages, page > 0); }
    private static ResponseStatusException bad(String msg) { return new ResponseStatusException(HttpStatus.BAD_REQUEST, msg); }
    private static ResponseStatusException missing() { return new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài học hoặc câu"); }
    private static ResponseStatusException conflict(String msg) { return new ResponseStatusException(HttpStatus.CONFLICT, msg); }
}
