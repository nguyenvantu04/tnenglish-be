package com.example.tnenglish.vocabularyservice.reading.context;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.reading.context.ContextPassageGenerator.*;
import com.example.tnenglish.vocabularyservice.reading.context.ContextReadingDtos.*;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.*;
import java.util.function.Supplier;

/** Kho bài tập riêng: không gọi SessionEngine/progress/SRS. SQL transaction ngắn, LLM ngoài transaction. */
@Service
public class ContextReadingService {
    private static final String TABLE = "dbo.vocabulary_context_reading";
    private final JdbcTemplate jdbc;
    private final ObjectMapper mapper;
    private final TransactionTemplate tx;
    private final CatalogQueryService catalog;
    private final ContextReadingSettings settings;
    private final ContextPassageGenerator generator;
    private final VocabularyWriteGate writes;
    private com.example.tnenglish.common.ai.AiAllowance allowance;
    @org.springframework.beans.factory.annotation.Autowired
    void useAllowance(com.example.tnenglish.common.ai.AiAllowance allowance) {
        this.allowance=allowance; allowance.register("vocabulary.context-reading",settings::dailyLimit);
    }

    public record Snapshot(CreateRequest request, Input input) {}
    private record Row(String id, String owner, long wordSetId, String requestJson, String status,
                       String failure, String exerciseJson, String stateJson, long revision, Instant expiresAt) {}
    public static class State {
        public Map<String, String> answers = new LinkedHashMap<>();
        public boolean assisted;
        public boolean bankOpened;
        public boolean hintsOpened;
        public Integer firstScore;
        public Map<String, String> firstAnswers;
        public Boolean firstAssisted;
        public Integer latestScore;
        public List<ResultView> results = new ArrayList<>();
        public boolean revealed;
        public String lastRequestId;
        public String lastOperation;
        public String lastPayload;
    }

    public ContextReadingService(JdbcTemplate jdbc, ObjectMapper mapper, PlatformTransactionManager tm,
                                 CatalogQueryService catalog, ContextReadingSettings settings,
                                 ContextPassageGenerator generator, VocabularyWriteGate writes) {
        this.jdbc = jdbc;
        this.mapper = mapper;
        this.tx = new TransactionTemplate(tm);
        this.catalog = catalog;
        this.settings = settings;
        this.generator = generator;
        this.writes = writes;
    }

    public JobView create(Learner learner, CreateRequest request, String key) {
        requireEnabled();
        requireLearner(learner);
        if (!settings.available()) fail(VocabularyErrorCode.CONTEXT_READING_DISABLED);
        writes.assertEnabled();
        requireKey(key);
        if (request.targetCount() != 4 && request.targetCount() != 6) fail(VocabularyErrorCode.REQUEST_INVALID);
        catalog.wordSet(request.wordSetId()); // quyền premium/published hiện thời trước khi tạo job
        return transaction(() -> {
            jdbc.queryForObject("SELECT id FROM dbo.vocabulary_context_reading_guard WITH (UPDLOCK,HOLDLOCK) WHERE id=1", Integer.class);
            List<Row> existing = jdbc.query("SELECT * FROM " + TABLE + " WHERE owner_id=? AND request_key=?", this::row, learner.userId(), key);
            if (!existing.isEmpty()) {
                Row previous = existing.getFirst();
                if (!decode(previous.requestJson(), Snapshot.class).request().equals(request)) fail(VocabularyErrorCode.IDEMPOTENCY_KEY_REUSED);
                requireLive(previous);
                return job(previous);
            }
            Integer active = jdbc.queryForObject("SELECT COUNT(*) FROM " + TABLE + " WHERE owner_id=? AND status IN ('QUEUED','RUNNING') AND expires_at>SYSUTCDATETIME()", Integer.class, learner.userId());
            if (active != null && active > 0) fail(VocabularyErrorCode.CONTEXT_READING_BUSY);
            Integer daily = jdbc.queryForObject("SELECT COUNT(*) FROM " + TABLE + " WHERE owner_id=? AND created_at >= CONVERT(date,SYSUTCDATETIME())", Integer.class, learner.userId());
            Integer global = jdbc.queryForObject("SELECT COUNT(*) FROM " + TABLE + " WHERE created_at >= DATEADD(hour,-1,SYSUTCDATETIME())", Integer.class);
            if (daily == null || global == null || daily >= allowance.limit("vocabulary.context-reading",learner.userId(),Math.max(1,settings.dailyLimit()))
                    || global >= Math.max(1, settings.globalHourlyLimit())) fail(VocabularyErrorCode.CONTEXT_READING_LIMIT);
            // Chỉ lấy dữ liệu được catalog cho phép; không gửi ID người học hoặc thông tin tài khoản sang AI.
            var words = catalog.listWords(request.wordSetId(), null, null, 0, 50, false).items();
            Map<String, Target> unique = new LinkedHashMap<>();
            for (var word : words) {
                String text = word.word() == null ? "" : word.word().strip();
                if (!text.matches("[A-Za-z]+(?:[ '-][A-Za-z]+)*") || text.length() > 40
                        || word.meaning() == null || word.meaning().isBlank()) continue;
                unique.putIfAbsent(ContextPassageGenerator.normalize(text), new Target(word.id(), text,
                        truncate(word.meaning(), 300), truncate(word.partOfSpeech(), 60)));
            }
            List<Target> pool = new ArrayList<>(unique.values());
            Collections.shuffle(pool);
            List<Target> selected = new ArrayList<>();
            for (Target candidate : pool) {
                // Tránh các cụm lồng nhau ("bus" / "bus stop") làm gap mơ hồ hoặc occurrence chồng lấn.
                String normalized = ContextPassageGenerator.normalize(candidate.word());
                if (selected.stream().anyMatch(t -> normalized.contains(ContextPassageGenerator.normalize(t.word()))
                        || ContextPassageGenerator.normalize(t.word()).contains(normalized))) continue;
                selected.add(candidate);
                if (selected.size() == request.targetCount()) break;
            }
            if (selected.size() < request.targetCount()) fail(VocabularyErrorCode.INSUFFICIENT_ELIGIBLE_WORDS);
            String id = UUID.randomUUID().toString();
            Snapshot snapshot = new Snapshot(request, new Input(request.wordSetId(), request.targetCount(), request.level(), selected));
            jdbc.update("INSERT INTO " + TABLE + " (id,owner_id,word_set_id,request_key,request_json,status,state_json,revision,created_at,updated_at,expires_at) VALUES (?,?,?,?,?,'QUEUED',?,0,SYSUTCDATETIME(),SYSUTCDATETIME(),DATEADD(day,?,SYSUTCDATETIME()))",
                    id, learner.userId(), request.wordSetId(), key, encode(snapshot), encode(new State()), Math.max(1, Math.min(settings.retentionDays(), 30)));
            return new JobView(id, "QUEUED", null);
        });
    }

    public JobView getJob(Learner learner, String id) { return job(owned(learner, id, false)); }

    public JobView latest(Learner learner, long wordSetId) {
        requireEnabled();
        requireLearner(learner);
        catalog.wordSet(wordSetId);
        var rows = jdbc.query("SELECT TOP(1) * FROM " + TABLE + " WHERE owner_id=? AND word_set_id=? AND expires_at>SYSUTCDATETIME() AND status IN ('QUEUED','RUNNING','READY') ORDER BY created_at DESC", this::row, learner.userId(), wordSetId);
        return rows.isEmpty() ? null : job(rows.getFirst());
    }

    public JobView cancel(Learner learner, String id) {
        writes.assertEnabled();
        Row row = owned(learner, id, false);
        jdbc.update("UPDATE " + TABLE + " SET status='CANCELLED',updated_at=SYSUTCDATETIME() WHERE id=? AND owner_id=? AND status IN ('QUEUED','RUNNING')", id, learner.userId());
        return job(owned(learner, row.id(), false));
    }

    public ExerciseView get(Learner learner, String id) {
        Row row = owned(learner, id, true);
        return view(row, decode(row.stateJson(), State.class));
    }

    public ExerciseView action(Learner learner, String id, String operation, ActionRequest request) {
        writes.assertEnabled();
        requireEnabled();
        Row access = owned(learner, id, true);
        return transaction(() -> {
            Row row = jdbc.queryForObject("SELECT * FROM " + TABLE + " WITH (UPDLOCK,HOLDLOCK) WHERE id=? AND owner_id=?", this::row, access.id(), learner.userId());
            if (row == null) fail(VocabularyErrorCode.RESOURCE_NOT_FOUND);
            requireLive(row);
            State state = decode(row.stateJson(), State.class);
            String payload = encode(request);
            if (request.requestId().equals(state.lastRequestId)) {
                if (!operation.equals(state.lastOperation) || !payload.equals(state.lastPayload)) fail(VocabularyErrorCode.IDEMPOTENCY_KEY_REUSED);
                return view(row, state);
            }
            if (request.revision() != row.revision()) fail(VocabularyErrorCode.REVISION_CONFLICT);
            Passage passage = decode(row.exerciseJson(), Passage.class);
            if (request.answers() != null) {
                Set<String> ids = new HashSet<>(passage.gaps().stream().map(Gap::id).toList());
                if (!ids.containsAll(request.answers().keySet())) fail(VocabularyErrorCode.REQUEST_INVALID);
            }
            if (state.revealed && !operation.equals("reveal")) fail(VocabularyErrorCode.INVALID_SESSION_STATE);
            if (!state.revealed && request.answers() != null) {
                Map<String, String> next = new LinkedHashMap<>();
                for (Gap gap : passage.gaps()) {
                    String answer = request.answers().getOrDefault(gap.id(), "");
                    // Ô đã đúng phải được khóa cả ở server, không chỉ thuộc tính readonly của FE.
                    boolean locked = state.results.stream().anyMatch(r -> r.gapId().equals(gap.id()) && r.status().equals("correct"));
                    next.put(gap.id(), locked ? state.answers.getOrDefault(gap.id(), "") : answer.strip());
                }
                state.answers = next;
            }
            switch (operation) {
                case "draft" -> {}
                case "assistance" -> {
                    if (!Set.of("BANK", "HINTS").contains(request.assistance() == null ? "" : request.assistance())) fail(VocabularyErrorCode.REQUEST_INVALID);
                    state.assisted = true;
                    if ("BANK".equals(request.assistance())) state.bankOpened = true;
                    else state.hintsOpened = true;
                }
                case "check" -> {
                    List<ResultView> results = new ArrayList<>();
                    int score = 0;
                    for (Gap gap : passage.gaps()) {
                        String answer = state.answers.getOrDefault(gap.id(), "");
                        boolean correct = ContextPassageGenerator.normalize(answer).equals(ContextPassageGenerator.normalize(gap.word()));
                        if (correct) score++;
                        results.add(new ResultView(gap.id(), answer, correct ? "correct" : answer.isBlank() ? "unanswered" : "incorrect"));
                    }
                    if (state.firstScore == null) {
                        state.firstScore = score;
                        state.firstAssisted = state.assisted;
                        state.firstAnswers = Map.copyOf(state.answers);
                    }
                    state.latestScore = score;
                    state.results = results;
                }
                case "reveal" -> {
                    if (state.firstScore == null) fail(VocabularyErrorCode.INVALID_SESSION_STATE);
                    state.revealed = true;
                    state.assisted = true;
                }
                default -> fail(VocabularyErrorCode.REQUEST_INVALID);
            }
            state.lastRequestId = request.requestId();
            state.lastOperation = operation;
            state.lastPayload = payload;
            jdbc.update("UPDATE " + TABLE + " SET state_json=?,revision=revision+1,updated_at=SYSUTCDATETIME() WHERE id=? AND owner_id=?", encode(state), id, learner.userId());
            Row updated = new Row(row.id(), row.owner(), row.wordSetId(), row.requestJson(), row.status(), row.failure(), row.exerciseJson(), encode(state), row.revision() + 1, row.expiresAt());
            return view(updated, state);
        });
    }

    /** Claim job bằng khoá SQL Server; không dùng security thread-local hay transaction trong lúc gọi AI. */
    @Scheduled(fixedDelay = 1500, scheduler = "contextReadingScheduler")
    public void processNext() {
        if (!settings.available() || !writes.enabled()) return;
        // Restart không được tự phát lại lời gọi AI có chi phí chưa biết. Cho phép learner tạo job mới rõ ràng.
        jdbc.update("UPDATE " + TABLE + " SET status='FAILED',failure_code='CONTEXT_READING_PROVIDER_UNAVAILABLE',updated_at=SYSUTCDATETIME() WHERE status='RUNNING' AND updated_at<DATEADD(minute,-5,SYSUTCDATETIME())");
        Row claimed = transaction(() -> {
            List<Row> rows = jdbc.query("SELECT TOP(1) * FROM " + TABLE + " WITH (UPDLOCK,READPAST,READCOMMITTEDLOCK) WHERE status='QUEUED' AND expires_at>SYSUTCDATETIME() ORDER BY created_at", this::row);
            if (rows.isEmpty()) return null;
            Row row = rows.getFirst();
            jdbc.update("UPDATE " + TABLE + " SET status='RUNNING',updated_at=SYSUTCDATETIME() WHERE id=?", row.id());
            return row;
        });
        if (claimed == null) return;
        try {
            Passage passage = generator.generate(decode(claimed.requestJson(), Snapshot.class).input(),
                    () -> settings.available() && writes.enabled() && "RUNNING".equals(jdbc.queryForObject(
                            "SELECT CASE WHEN expires_at>SYSUTCDATETIME() THEN status ELSE 'EXPIRED' END FROM " + TABLE + " WHERE id=?", String.class, claimed.id())));
            jdbc.update("UPDATE " + TABLE + " SET status='READY',exercise_json=?,updated_at=SYSUTCDATETIME() WHERE id=? AND status='RUNNING' AND expires_at>SYSUTCDATETIME()", encode(passage), claimed.id());
        } catch (Exception ex) {
            String code = ex instanceof AppException app && app.getErrorCode() instanceof VocabularyErrorCode vocabulary
                    ? vocabulary.name() : "CONTEXT_READING_PROVIDER_UNAVAILABLE";
            jdbc.update("UPDATE " + TABLE + " SET status='FAILED',failure_code=?,updated_at=SYSUTCDATETIME() WHERE id=? AND status='RUNNING'", code, claimed.id());
        }
    }

    private ExerciseView view(Row row, State state) {
        Passage p = decode(row.exerciseJson(), Passage.class);
        var gaps = p.gaps().stream().map(g -> new GapView(g.id(), g.index(), state.hintsOpened ? g.hint() : null)).toList();
        var explanations = state.revealed ? p.gaps().stream().map(g -> new ExplanationView(g.id(), g.word(), g.hint(), g.explanationVi(), g.explanationEn())).toList() : List.<ExplanationView>of();
        return new ExerciseView(row.id(), row.wordSetId(), p.title(), p.level(), p.passage(), p.wordCount(), gaps,
                row.revision(), state.answers, state.bankOpened ? p.bank() : List.of(), state.assisted,
                state.firstScore, state.firstAssisted, state.latestScore, state.results, state.revealed,
                state.revealed ? p.completePassage() : null, explanations, row.expiresAt().toString());
    }

    private Row owned(Learner learner, String id, boolean ready) {
        requireEnabled();
        requireLearner(learner);
        if (id == null || !id.matches("[a-fA-F0-9-]{36}")) fail(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        List<Row> rows = jdbc.query("SELECT * FROM " + TABLE + " WHERE id=? AND owner_id=?", this::row, id, learner.userId());
        if (rows.isEmpty()) fail(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        Row row = rows.getFirst();
        requireLive(row);
        catalog.wordSet(row.wordSetId()); // Không tiếp tục truy cập khi nội dung bị ẩn hoặc quyền premium hết hạn.
        if (ready && !row.status().equals("READY")) fail(VocabularyErrorCode.INVALID_SESSION_STATE);
        return row;
    }
    private Row row(ResultSet rs, int index) throws SQLException {
        return new Row(rs.getString("id"), rs.getString("owner_id"), rs.getLong("word_set_id"),
                rs.getString("request_json"), rs.getString("status"), rs.getString("failure_code"),
                rs.getString("exercise_json"), rs.getString("state_json"), rs.getLong("revision"),
                rs.getTimestamp("expires_at").toLocalDateTime().toInstant(java.time.ZoneOffset.UTC));
    }
    private JobView job(Row row) { return new JobView(row.id(), row.status(), row.failure()); }
    private void requireLive(Row row) { if (row.expiresAt().isBefore(Instant.now())) fail(VocabularyErrorCode.SESSION_EXPIRED); }
    private void requireEnabled() { if (!settings.enabled()) fail(VocabularyErrorCode.CONTEXT_READING_DISABLED); }
    private void requireLearner(Learner learner) { if (!learner.authenticated()) fail(VocabularyErrorCode.AUTH_REQUIRED); }
    private void requireKey(String key) { if (key == null || !key.matches("[a-zA-Z0-9-]{16,64}")) fail(VocabularyErrorCode.REQUEST_INVALID); }
    private static String truncate(String value, int max) { return value == null ? "" : value.substring(0, Math.min(value.length(), max)); }
    private static void fail(VocabularyErrorCode code) { throw new AppException(code); }
    private <T> T transaction(Supplier<T> work) { return tx.execute(status -> work.get()); }
    private String encode(Object value) {
        try { return mapper.writeValueAsString(value); }
        catch (Exception ex) { throw new IllegalStateException("Context reading serialization failed", ex); }
    }
    private <T> T decode(String value, Class<T> type) {
        try { return mapper.readValue(value, type); }
        catch (Exception ex) { throw new IllegalStateException("Context reading stored data invalid", ex); }
    }
}
