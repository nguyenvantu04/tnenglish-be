package com.example.tnenglish.learning;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.util.CurrentUserProvider;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.sql.Timestamp;
import java.time.*;
import java.time.temporal.TemporalAdjusters;
import java.util.*;

/** API owns active-time receipts; content/progress remains owned by the skill services. */
@RestController
@RequestMapping("/me/learning-activity")
public class LearningActivityController {
    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final JdbcTemplate jdbc;
    private final CurrentUserProvider users;
    private final RestClient contentClient;
    private final String dictationUrl;
    private final String vocabularyUrl;
    private final String speakingUrl;
    private final String speakingToken;
    @Value("${app.learning.reading-url:http://localhost:8087}")
    private String readingUrl;
    @Value("${app.learning.reading-enabled:true}")
    private boolean readingEnabled;
    @Value("${app.learning.writing-url:http://localhost:8088}")
    private String writingUrl;
    @Value("${app.learning.writing-enabled:true}")
    private boolean writingEnabled;
    private final TransactionTemplate accountingTransaction;

    public LearningActivityController(JdbcTemplate jdbc, CurrentUserProvider users,
            @Value("${app.learning.dictation-url:http://localhost:8084}") String dictationUrl,
            @Value("${app.learning.vocabulary-url:http://localhost:8085}") String vocabularyUrl,
            @Value("${app.learning.speaking-url:http://localhost:8086}") String speakingUrl,
            @Value("${app.learning.speaking-token:${app.auth-service.internal-token:}}") String speakingToken) {
        this.jdbc = jdbc;
        this.accountingTransaction = new TransactionTemplate(new DataSourceTransactionManager(Objects.requireNonNull(jdbc.getDataSource())));
        this.users = users;
        this.dictationUrl = dictationUrl;
        this.vocabularyUrl = vocabularyUrl;
        this.speakingUrl = speakingUrl;
        this.speakingToken = speakingToken;
        var factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(1000);
        factory.setReadTimeout(2000);
        this.contentClient = RestClient.builder().requestFactory(factory).build();
    }

    private void requireAccessible(Start body, HttpServletRequest request) {
        String path;
        if ("VOCABULARY".equals(body.skill())) {
            try { UUID.fromString(body.contentRef()); }
            catch (IllegalArgumentException ex) { throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY); }
            path = vocabularyUrl + "/vocabulary/me/sessions/" + body.contentRef();
        } else if ("READING".equals(body.skill())) {
            if (!readingEnabled) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE);
            try { UUID.fromString(body.contentRef()); }
            catch (IllegalArgumentException ex) { throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY); }
            path = readingUrl + "/reading/me/attempts/" + body.contentRef() + "/activity-access";
        } else if ("WRITING".equals(body.skill())) {
            if (!writingEnabled) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE);
            try { UUID.fromString(body.contentRef()); }
            catch (IllegalArgumentException ex) { throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY); }
            path = writingUrl + "/writing/me/activity-contexts/" + body.contentRef() + "/access";
        } else if ("SPEAKING".equals(body.skill())) {
            try { UUID.fromString(body.contentRef()); }
            catch (IllegalArgumentException ex) { throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY); }
            path = speakingUrl + "/internal/speaking/sessions/" + body.contentRef() + "/access";
        } else {
            if (!body.contentRef().matches("[1-9][0-9]{0,17}")) throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY);
            path = dictationUrl + "/dictation-lessons/" + body.contentRef();
        }
        try {
            var call = contentClient.get().uri(path).header("Authorization", request.getHeader("Authorization"));
            if ("SPEAKING".equals(body.skill())) call = call.header("X-Speaking-User", users.getCurrentUserId()).header("X-Internal-Token", speakingToken);
            call.retrieve().toBodilessEntity();
        } catch (org.springframework.web.client.HttpClientErrorException ex) {
            if ("READING".equals(body.skill()) || "WRITING".equals(body.skill())) {
                throw new ResponseStatusException(ex.getStatusCode(), "Learning activity is not available");
            }
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Không thể xác minh nội dung học");
        } catch (RestClientException ex) {
            // Do not turn denied, deleted, unpublished or unavailable content into a successful clock.
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Không thể xác minh nội dung học");
        }
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, Object>> activityFailure(ResponseStatusException error) {
        return ResponseEntity.status(error.getStatusCode()).body(Map.of(
                "code", error.getStatusCode().value(),
                "message", error.getReason() == null ? "Activity request rejected" : error.getReason()));
    }

    public record Start(@NotBlank @Pattern(regexp = "DICTATION|SHADOWING|VOCABULARY|SPEAKING|READING|WRITING") String skill,
                        @NotBlank @Pattern(regexp = "[A-Za-z0-9-]{1,64}") String contentRef) {}
    public record Tick(@NotNull @Min(0) @Max(14400) Integer activeSeconds) {}
    /** activeSeconds is credited time; processedSeconds acknowledges even uncredited overlap. */
    public record Receipt(UUID id, int activeSeconds, LocalDate activityDate, int processedSeconds) {}

    private void lockUserDay(String user, LocalDate date) {
        Integer result = jdbc.execute(connection -> {
            // SQL Server JDBC setAutoCommit(false) defers BEGIN until the first write.
            // sp_getapplock is itself a stored procedure, so explicitly establish the
            // server transaction on this same bound connection before acquiring it.
            try (var begin = connection.createStatement()) {
                begin.execute("IF @@TRANCOUNT = 0 BEGIN TRANSACTION");
            }
            var statement = connection.prepareCall("{? = call sys.sp_getapplock(?,?,?,?,?)}");
            statement.registerOutParameter(1, java.sql.Types.INTEGER);
            statement.setString(2, "learning-active:" + user + ":" + date);
            statement.setString(3, "Exclusive");
            statement.setString(4, "Transaction");
            statement.setInt(5, 2000);
            statement.setString(6, "public");
            return statement;
        }, (org.springframework.jdbc.core.CallableStatementCallback<Integer>) statement -> {
            statement.execute();
            int code = statement.getInt(1);
            if (code < 0) {
                var warning = statement.getWarnings();
                // SQL's -999 is a parameter/transaction error, not lock contention.
                // Preserve diagnostics server-side without exposing database internals.
                if (warning != null) throw new java.sql.SQLException("Activity lock return " + code + ": " + warning.getMessage());
            }
            return code;
        });
        if (result == null || result < 0)
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Activity accounting lock unavailable (" + result + ")");
    }
    public record Day(LocalDate date, long activeSeconds) {}
    public record Week(String timezone, LocalDate from, LocalDate to, List<Day> days, long activeSeconds, int studyDays) {}

    @PostMapping("/sessions")
    public ApiResponse<Receipt> start(@Valid @RequestBody Start body, HttpServletRequest request) {
        String user = users.getCurrentUserId();
        requireAccessible(body, request);
        return accountingTransaction.execute(status -> createReceipt(body, user));
    }

    private ApiResponse<Receipt> createReceipt(Start body, String user) {
        Instant now = Instant.now();
        UUID id = UUID.randomUUID();
        LocalDate date = LocalDate.ofInstant(now, ZONE);
        lockUserDay(user, date);
        jdbc.update("INSERT INTO learning_active_sessions (id,user_id,skill,content_ref,activity_date,active_seconds,created_at,updated_at) VALUES (?,?,?,?,?,0,?,?)",
                id.toString(), user, body.skill(), body.contentRef(), date, Timestamp.from(now), Timestamp.from(now));
        jdbc.update("INSERT INTO learning_activity_cursors(receipt_id,processed_seconds,last_report_at) VALUES (?,0,?)", id.toString(), Timestamp.from(now));
        return ApiResponse.success("Đã bắt đầu đo thời gian học chủ động", new Receipt(id, 0, date, 0));
    }

    @PutMapping("/sessions/{id}")
    public ApiResponse<Receipt> tick(@PathVariable UUID id, @Valid @RequestBody Tick body, HttpServletRequest request) {
        String user = users.getCurrentUserId();
        // Recheck Reading outside accounting locks: a submitted/withdrawn attempt cannot keep an old clock running.
        var receipts = jdbc.queryForList("SELECT skill,content_ref FROM learning_active_sessions WHERE id=? AND user_id=?", id.toString(), user);
        if (receipts.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        var receipt = receipts.getFirst();
        if ("READING".equals(receipt.get("skill")) || "WRITING".equals(receipt.get("skill")))
            requireAccessible(new Start(receipt.get("skill").toString(), receipt.get("content_ref").toString()), request);
        return accountingTransaction.execute(status -> accountReceipt(id, body, user));
    }

    private ApiResponse<Receipt> accountReceipt(UUID id, Tick body, String user) {
        // Read ownership/date without a row lock first, then all mutations follow the same
        // user/day -> receipt lock order (including create), avoiding cross-receipt deadlocks.
        var dates = jdbc.queryForList("SELECT activity_date FROM learning_active_sessions WHERE id=? AND user_id=?", id.toString(), user);
        if (dates.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        LocalDate receiptDate = ((java.sql.Date) dates.getFirst().get("activity_date")).toLocalDate();
        lockUserDay(user, receiptDate);
        var rows = jdbc.queryForList("SELECT active_seconds,created_at,activity_date FROM learning_active_sessions WITH (UPDLOCK, ROWLOCK) WHERE id=? AND user_id=?", id.toString(), user);
        if (rows.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        var row = rows.getFirst();
        int previous = ((Number) row.get("active_seconds")).intValue();
        Instant created = ((Timestamp) row.get("created_at")).toInstant();
        LocalDate date = ((java.sql.Date) row.get("activity_date")).toLocalDate();
        Instant now = Instant.now();
        // A receipt cannot claim time before its creation, after midnight or after its four-hour cap.
        Instant end = date.plusDays(1).atStartOfDay(ZONE).toInstant();
        long elapsed = Math.max(0, Duration.between(created, now.isBefore(end) ? now : end).getSeconds());
        if (body.activeSeconds() > elapsed + 2) throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY);
        var cursors = jdbc.queryForList("SELECT processed_seconds,last_report_at FROM learning_activity_cursors WHERE receipt_id=?", id.toString());
        if (cursors.isEmpty()) {
            // A legacy receipt has no safe report window. Acknowledge without inventing
            // historical credit; the next fresh delta can be measured normally.
            int processed = Math.max(previous, body.activeSeconds());
            jdbc.update("INSERT INTO learning_activity_cursors(receipt_id,processed_seconds,last_report_at) VALUES (?,?,?)", id.toString(), processed, Timestamp.from(now));
            return ApiResponse.success("Đã đồng bộ bộ đếm", new Receipt(id, previous, date, processed));
        }
        var cursor = cursors.getFirst();
        int processed = ((Number) cursor.get("processed_seconds")).intValue();
        if (body.activeSeconds() <= processed)
            return ApiResponse.success("Đã xử lý báo cáo này", new Receipt(id, previous, date, processed));
        Instant lastReport = ((Timestamp) cursor.get("last_report_at")).toInstant();
        Instant windowEnd = now.isBefore(end) ? now : end;
        // Reported activity is eligible only in a recent server window, never an
        // idle budget accumulated since midnight. Delayed/offline reports may undercount.
        Instant windowStart = now.minusSeconds(30);
        if (lastReport.isAfter(windowStart)) windowStart = lastReport;
        if (created.isAfter(windowStart)) windowStart = created;
        var windows = jdbc.queryForList("SELECT accounted_through FROM learning_activity_windows WHERE user_id=? AND activity_date=?", user, date);
        if (!windows.isEmpty()) {
            Instant accounted = ((Timestamp) windows.getFirst().get("accounted_through")).toInstant();
            if (accounted.isAfter(windowStart)) windowStart = accounted;
        }
        long available = Math.max(0, Duration.between(windowStart, windowEnd).getSeconds());
        int credit = (int) Math.min(body.activeSeconds() - processed, available);
        // Consume the report's entire wall-clock window even when some seconds are
        // rejected; neither another receipt nor a replay after idle may reclaim it.
        if (windowEnd.isAfter(windowStart)) {
            if (windows.isEmpty())
                jdbc.update("INSERT INTO learning_activity_windows(user_id,activity_date,accounted_through) VALUES (?,?,?)", user, date, Timestamp.from(windowEnd));
            else
                jdbc.update("UPDATE learning_activity_windows SET accounted_through=? WHERE user_id=? AND activity_date=?", Timestamp.from(windowEnd), user, date);
        }
        int accepted = previous + credit;
        jdbc.update("UPDATE learning_activity_cursors SET processed_seconds=?,last_report_at=? WHERE receipt_id=?", body.activeSeconds(), Timestamp.from(now), id.toString());
        jdbc.update("UPDATE learning_active_sessions SET active_seconds=?,updated_at=? WHERE id=? AND user_id=?",
                accepted, Timestamp.from(now), id.toString(), user);
        return ApiResponse.success("Đã ghi thời gian học", new Receipt(id, accepted, date, body.activeSeconds()));
    }

    @GetMapping("/week")
    public ApiResponse<Week> week() {
        String user = users.getCurrentUserId();
        LocalDate today = LocalDate.now(ZONE);
        LocalDate from = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        var rows = jdbc.queryForList("SELECT activity_date, SUM(CAST(active_seconds AS bigint)) AS seconds FROM learning_active_sessions WHERE user_id=? AND activity_date BETWEEN ? AND ? GROUP BY activity_date", user, from, today);
        Map<LocalDate, Long> values = new HashMap<>();
        for (var row : rows) values.put(((java.sql.Date) row.get("activity_date")).toLocalDate(), ((Number) row.get("seconds")).longValue());
        List<Day> days = new ArrayList<>();
        for (int i = 0; i < 7; i++) days.add(new Day(from.plusDays(i), values.getOrDefault(from.plusDays(i), 0L)));
        long seconds = days.stream().mapToLong(Day::activeSeconds).sum();
        int count = (int) days.stream().filter(d -> d.activeSeconds() > 0).count();
        return ApiResponse.success("Thời gian học chủ động trong tuần", new Week(ZONE.getId(), from, from.plusDays(6), days, seconds, count));
    }
}
