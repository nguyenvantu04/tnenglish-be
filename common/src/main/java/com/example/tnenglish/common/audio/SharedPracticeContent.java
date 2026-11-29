package com.example.tnenglish.common.audio;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;

import java.nio.file.*;
import java.security.MessageDigest;
import java.util.*;

/** Explicit immutable snapshots. Same SQL Server/storage deployment only; never edits an existing counterpart. */
public final class SharedPracticeContent {
    private static final String REGISTRY = "tnenglish_dictation.dbo.";
    private final JdbcTemplate jdbc;
    private final ObjectMapper mapper;
    private final TransactionTemplate transaction;
    private final Path dictationRoot, shadowingRoot, vault;

    public SharedPracticeContent(JdbcTemplate jdbc, ObjectMapper mapper, PlatformTransactionManager manager,
                                 String dictationRoot, String shadowingRoot, String vault) {
        this.jdbc = jdbc;
        this.mapper = mapper;
        this.transaction = new TransactionTemplate(manager);
        this.dictationRoot = Path.of(dictationRoot).toAbsolutePath().normalize();
        this.shadowingRoot = Path.of(shadowingRoot).toAbsolutePath().normalize();
        this.vault = Path.of(vault).toAbsolutePath().normalize();
    }

    public record Cue(double start, double end, String transcript, String wordTimings) {}
    public record Snapshot(String title, String description, String youtubeUrl, String level,
                           String audioSha256, List<Cue> sentences) {}
    public record Request(String expectedFingerprint) {}
    public record State(String fingerprint, String contentId, Long version, Long counterpartId, String targetModule) {}
    public record Result(String contentId, long version, long lessonId, String targetModule, boolean created) {}
    private record Current(Snapshot snapshot, Path audio, String fingerprint) {}
    private record Version(String id, String contentId, long number) {}

    public State state(String module, long id) {
        return transaction.execute(s -> {
            lock();
            Current current = current(module, id);
            var versions = linked(module, id);
            Version version = versions.isEmpty() ? null : versions.getFirst();
            Long counterpart = version == null ? null : counterpart(version.id(), other(module));
            return new State(current.fingerprint(), version == null ? null : version.contentId(),
                    version == null ? null : version.number(), counterpart, other(module));
        });
    }

    public Result share(String module, long id, Request request, String actor) {
        if (request == null || request.expectedFingerprint() == null || !request.expectedFingerprint().matches("[a-f0-9]{64}"))
            throw conflict("Mở lại bài học để lấy phiên bản nội dung hiện tại");
        if (actor == null || actor.isBlank() || actor.length() > 128) throw conflict("Không xác định được người biên tập");
        return transaction.execute(s -> {
            // One registry-row lock on both service datasources avoids opposite-mode lock ordering.
            lock();
            Current current = current(module, id);
            if (!current.fingerprint().equals(request.expectedFingerprint())) throw conflict("Nội dung đã thay đổi. Mở lại bài trước khi dùng chung");
            var linked = linked(module, id);
            String contentId = linked.isEmpty() ? UUID.randomUUID().toString() : linked.getFirst().contentId();
            var known = jdbc.query("SELECT id,content_id,version_number FROM " + REGISTRY
                            + "practice_content_versions WHERE content_id=CONVERT(uniqueidentifier,?) AND fingerprint=?",
                    (r, n) -> new Version(r.getString(1), r.getString(2), r.getLong(3)), contentId, current.fingerprint());
            Version version;
            if (known.isEmpty()) {
                long number = jdbc.queryForObject("SELECT COALESCE(MAX(version_number),0)+1 FROM " + REGISTRY
                        + "practice_content_versions WITH(UPDLOCK,HOLDLOCK) WHERE content_id=CONVERT(uniqueidentifier,?)", Long.class, contentId);
                version = new Version(UUID.randomUUID().toString(), contentId, number);
                // Snapshot media is copied first, verified, and never exposed as a mutable lesson directory.
                Path stored = vault.resolve(version.id()).resolve("full.mp3");
                copy(current.audio(), stored, current.snapshot().audioSha256());
                jdbc.update("INSERT " + REGISTRY + "practice_content_versions(id,content_id,version_number,fingerprint,audio_sha256,payload,origin_module,origin_lesson_id,created_by) VALUES(CONVERT(uniqueidentifier,?),CONVERT(uniqueidentifier,?),?,?,?,?,?,?,?)",
                        version.id(), contentId, number, current.fingerprint(), current.snapshot().audioSha256(), json(current.snapshot()), module, id, actor);
            } else version = known.getFirst();
            link(module, id, version.id());
            String target = other(module);
            Long existing = counterpart(version.id(), target);
            if (existing != null) return new Result(contentId, version.number(), existing, target, false);
            // Materialize from the immutable payload, not from subsequently editable source rows.
            Snapshot snapshot = snapshot(version.id());
            long targetId = create(target, snapshot, actor);
            String fileName = "shared-" + UUID.randomUUID() + ".mp3";
            Path destination = root(target).resolve(target.equals("dictation") ? Long.toString(targetId) : "lesson-" + targetId).resolve(fileName);
            copy(vault.resolve(version.id()).resolve("full.mp3"), destination, snapshot.audioSha256());
            String audioUrl = target.equals("dictation") ? "dictation/" + targetId + "/" + fileName : "/shadowing/catalog-media/lesson-" + targetId + "/" + fileName;
            jdbc.update("UPDATE " + table(target, "lessons") + " SET audio_url=? WHERE id=?", audioUrl, targetId);
            int order = 0;
            for (Cue cue : snapshot.sentences()) {
                String columns = target.equals("shadowing") ? ",archived" : "";
                String values = target.equals("shadowing") ? ",0" : "";
                jdbc.update("INSERT " + table(target, "sentences") + "(lesson_id,order_index,start_time,end_time,audio_url,transcript,word_timings,created_at" + columns + ") VALUES(?,?,?,?,?,?,?,SYSDATETIMEOFFSET()" + values + ")",
                        targetId, order++, cue.start(), cue.end(), audioUrl, cue.transcript(), cue.wordTimings());
            }
            link(target, targetId, version.id());
            // No report, approval, publication, topic, result or attempt is copied.
            return new Result(contentId, version.number(), targetId, target, true);
        });
    }

    private Current current(String module, long id) {
        other(module); // strict module allowlist before any SQL identifier construction
        var rows = jdbc.queryForList("SELECT * FROM " + table(module, "lessons") + " WITH(UPDLOCK,HOLDLOCK) WHERE id=?", id);
        if (rows.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy bài học");
        var lesson = rows.getFirst();
        if (!Set.of("DRAFT", "PUBLISHED").contains(text(lesson, "status"))) throw conflict("Chỉ dùng chung bài nháp hoặc bài đã xuất bản hoàn tất");
        String audioUrl = text(lesson, "audio_url");
        Path audio = audio(module, id, audioUrl);
        String active = module.equals("shadowing") ? " AND archived=0" : "";
        var cues = jdbc.query("SELECT start_time,end_time,transcript,word_timings,audio_url FROM " + table(module, "sentences") + " WITH(UPDLOCK,HOLDLOCK) WHERE lesson_id=?" + active + " ORDER BY order_index,id",
                (r, n) -> {
                    String separate = r.getString("audio_url");
                    if (separate != null && !separate.isBlank() && !separate.equals(audioUrl)) throw conflict("Chưa hỗ trợ dùng chung bài có audio riêng từng câu");
                    return new Cue(r.getDouble(1), r.getDouble(2), r.getString(3), r.getString(4));
                }, id);
        if (cues.isEmpty() || cues.size() > 2000) throw conflict("Bài cần có từ 1 đến 2000 câu đã lưu");
        for (Cue cue : cues) {
            if (!Double.isFinite(cue.start()) || !Double.isFinite(cue.end()) || cue.start() < 0 || cue.end() <= cue.start()
                    || cue.transcript() == null || cue.transcript().isBlank() || cue.transcript().length() > 2000)
                throw conflict("Sửa transcript hoặc khoảng câu không hợp lệ trước khi dùng chung");
        }
        Snapshot snapshot = new Snapshot(text(lesson, "title"), text(lesson, "description"), text(lesson, "youtube_url"), text(lesson, "level"), digest(audio), cues);
        return new Current(snapshot, audio, digest(json(snapshot).getBytes(java.nio.charset.StandardCharsets.UTF_8)));
    }

    private List<Version> linked(String module, long id) {
        return jdbc.query("SELECT v.id,v.content_id,v.version_number FROM " + REGISTRY + "practice_content_links l JOIN " + REGISTRY
                        + "practice_content_versions v ON v.id=l.version_id WHERE l.module=? AND l.lesson_id=?",
                (r, n) -> new Version(r.getString(1), r.getString(2), r.getLong(3)), module, id);
    }
    private Long counterpart(String version, String module) {
        var ids = jdbc.query("SELECT l.lesson_id FROM " + REGISTRY + "practice_content_links l JOIN " + table(module, "lessons")
                        + " p ON p.id=l.lesson_id WHERE l.module=? AND l.version_id=CONVERT(uniqueidentifier,?) ORDER BY l.lesson_id",
                (r, n) -> r.getLong(1), module, version);
        String fingerprint = jdbc.queryForObject("SELECT fingerprint FROM " + REGISTRY + "practice_content_versions WHERE id=CONVERT(uniqueidentifier,?)", String.class, version);
        for (Long id : ids) {
            try {
                if (current(module, id).fingerprint().equals(fingerprint)) return id;
            } catch (ResponseStatusException ignored) {
                // A locally changed, archived or missing-media counterpart is not this immutable version anymore.
            }
        }
        return null;
    }
    private void link(String module, long id, String version) {
        int changed = jdbc.update("UPDATE " + REGISTRY + "practice_content_links SET version_id=CONVERT(uniqueidentifier,?),linked_at=SYSDATETIMEOFFSET() WHERE module=? AND lesson_id=?", version, module, id);
        if (changed == 0) jdbc.update("INSERT " + REGISTRY + "practice_content_links(module,lesson_id,version_id) VALUES(?,?,CONVERT(uniqueidentifier,?))", module, id, version);
    }
    private Snapshot snapshot(String id) {
        String payload = jdbc.queryForObject("SELECT payload FROM " + REGISTRY + "practice_content_versions WHERE id=CONVERT(uniqueidentifier,?)", String.class, id);
        try { return mapper.readValue(payload, Snapshot.class); }
        catch (Exception e) { throw conflict("Không đọc được phiên bản nội dung"); }
    }
    private long create(String module, Snapshot s, String actor) {
        String extra = module.equals("shadowing") ? ",content_version" : ",created_by";
        Object value = module.equals("shadowing") ? 0L : actor;
        if (module.equals("dictation") && actor.length() > 36) throw conflict("Mã người biên tập không hợp lệ");
        return jdbc.queryForObject("INSERT " + table(module, "lessons") + "(title,description,youtube_url,level,status,created_at,updated_at" + extra
                + ") OUTPUT inserted.id VALUES(?,?,?,?,'DRAFT',SYSDATETIMEOFFSET(),SYSDATETIMEOFFSET(),?)", Long.class,
                s.title(), s.description(), s.youtubeUrl(), s.level(), value);
    }
    private void lock() {
        Integer result = jdbc.queryForObject("SELECT id FROM " + REGISTRY + "practice_content_mutex WITH(UPDLOCK,HOLDLOCK) WHERE id=1", Integer.class);
        if (result == null || result != 1) throw conflict("Chưa khởi tạo khóa kho nội dung dùng chung");
    }
    private Path audio(String module, long id, String raw) {
        String prefix = module.equals("dictation") ? "dictation/" : "/shadowing/catalog-media/";
        if (raw == null || !raw.startsWith(prefix) || raw.contains("..") || raw.contains("\\") || !raw.endsWith(".mp3")) throw conflict("Cần audio MP3 nội bộ trước khi dùng chung");
        if (module.equals("dictation") && !raw.startsWith("dictation/" + id + "/")) throw conflict("Audio không thuộc bài nguồn");
        Path file = root(module).resolve(raw.substring(prefix.length())).normalize();
        try {
            if (!Files.isRegularFile(file) || !file.toRealPath().startsWith(root(module).toRealPath()) || Files.size(file) > 200L * 1024 * 1024)
                throw conflict("Không tìm thấy audio nội bộ hợp lệ (tối đa 200 MB)");
        } catch (java.io.IOException e) { throw conflict("Không đọc được audio nguồn"); }
        return file;
    }
    private void copy(Path source, Path destination, String hash) {
        try {
            Files.createDirectories(destination.getParent());
            if (Files.exists(destination)) throw conflict("Đường dẫn media đã tồn tại; không được ghi đè");
            Files.copy(source, destination);
            if (!digest(destination).equals(hash)) { Files.deleteIfExists(destination); throw conflict("Audio đã thay đổi trong khi sao chép"); }
        } catch (java.io.IOException e) { throw conflict("Không lưu được audio phiên bản; chưa tạo bài dùng chung"); }
        // On DB rollback an unreferenced copy may remain. Retention cleanup must never delete referenced versions.
    }
    private String json(Object value) {
        try { return mapper.writeValueAsString(value); }
        catch (Exception e) { throw conflict("Không thể lưu phiên bản nội dung"); }
    }
    private static String digest(Path file) {
        try (var in = Files.newInputStream(file)) {
            var digest = MessageDigest.getInstance("SHA-256");
            byte[] buffer = new byte[65536]; int n;
            while ((n = in.read(buffer)) != -1) digest.update(buffer, 0, n);
            return HexFormat.of().formatHex(digest.digest());
        } catch (Exception e) { throw conflict("Không đọc được audio để xác minh phiên bản"); }
    }
    private static String digest(byte[] data) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(data)); }
        catch (Exception e) { throw new IllegalStateException(e); }
    }
    private Path root(String module) { return module.equals("dictation") ? dictationRoot : shadowingRoot; }
    private static String text(Map<String, Object> row, String key) { Object value = row.get(key); return value == null ? null : value.toString(); }
    private static String other(String module) {
        return switch (module) { case "dictation" -> "shadowing"; case "shadowing" -> "dictation"; default -> throw conflict("Chế độ không hợp lệ"); };
    }
    private static String table(String module, String suffix) { other(module); return "tnenglish_" + module + ".dbo." + module + "_" + suffix; }
    private static ResponseStatusException conflict(String message) { return new ResponseStatusException(HttpStatus.CONFLICT, message); }
}
