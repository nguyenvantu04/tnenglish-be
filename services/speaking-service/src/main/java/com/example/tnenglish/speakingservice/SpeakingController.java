package com.example.tnenglish.speakingservice;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.speakingservice.assessment.ReportService;
import com.example.tnenglish.speakingservice.catalog.CatalogService;
import com.example.tnenglish.speakingservice.security.SpeakingUser;
import com.example.tnenglish.speakingservice.session.SessionService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/speaking")
public class SpeakingController {
    private final SpeakingUser users;
    private final CatalogService catalog;
    private final SessionService sessions;
    private final ReportService reports;

    public SpeakingController(SpeakingUser users, CatalogService catalog, SessionService sessions, ReportService reports) {
        this.users = users;
        this.catalog = catalog;
        this.sessions = sessions;
        this.reports = reports;
    }

    @GetMapping("/options")
    public ApiResponse<Map<String, Object>> options() { return ApiResponse.success("Tùy chọn luyện nói", sessions.options(users.id())); }

    @GetMapping("/voices/{voiceName}/preview")
    public ResponseEntity<byte[]> voicePreview(@PathVariable String voiceName) {
        return ResponseEntity.ok()
                .contentType(MediaType.valueOf("audio/wav"))
                .header(HttpHeaders.CACHE_CONTROL, "no-store")
                .body(sessions.voicePreview(users.id(), voiceName));
    }

    @GetMapping("/categories")
    public ApiResponse<List<com.example.tnenglish.common.topics.TopicSnapshot.Topic>> categories() {
        return ApiResponse.success("Danh mục luyện nói", catalog.categories());
    }

    @GetMapping("/scenarios")
    public ApiResponse<?> scenarios(@RequestParam(required = false) String level,
                                    @RequestParam(required = false) Long topicId,
                                    @RequestParam(required = false) String lessonMode,
                                    @RequestParam(required = false) String q,
                                    @RequestParam(required = false) Integer page,
                                    @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.success("Tình huống đã xuất bản", page == null
                ? catalog.published(level, topicId, lessonMode, q)
                : catalog.publishedPage(level, topicId, lessonMode, q, page, size));
    }

    @GetMapping("/scenarios/{id}")
    public ApiResponse<Map<String, Object>> scenario(@PathVariable UUID id) {
        return ApiResponse.success("Chi tiết tình huống", catalog.publishedOne(id));
    }

    @PostMapping("/sessions")
    public ResponseEntity<ApiResponse<Map<String, Object>>> create(@RequestHeader(value = "Idempotency-Key", required = false) String key,
                                                                  @Valid @RequestBody Create body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success("Đã tạo phiên",
                sessions.create(users.id(), body.scenarioId(), body.supportMode(), body.durationSeconds(), key, body.ageConfirmed(),
                        body.voiceName(), body.lessonMode(), body.level(), body.topic(), body.turnVoiceName())));
    }

    @GetMapping("/sessions")
    public ApiResponse<Map<String, Object>> history(@RequestParam(defaultValue = "0") int page,
                                                   @RequestParam(required = false) String mode,
                                                   @RequestParam(required = false) String lessonMode,
                                                   @RequestParam(required = false) String status,
                                                   @RequestParam(required = false) java.time.LocalDate from,
                                                   @RequestParam(required = false) java.time.LocalDate to) {
        return ApiResponse.success("Lịch sử luyện nói", sessions.history(users.id(), page, mode, lessonMode, status, from, to));
    }

    @GetMapping("/sessions/{id}")
    public ApiResponse<Map<String, Object>> session(@PathVariable UUID id) {
        return ApiResponse.success("Phiên luyện nói", sessions.get(users.id(), id));
    }

    @PostMapping("/sessions/{id}/start")
    public ApiResponse<Map<String, Object>> start(@PathVariable UUID id) {
        return ApiResponse.success("Đã bắt đầu phiên", sessions.start(users.id(), id));
    }

    @PostMapping("/sessions/{id}/realtime/grants")
    public ResponseEntity<ApiResponse<Map<String, Object>>> grant(@PathVariable UUID id) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .body(ApiResponse.success("Đã cấp quyền kết nối", sessions.grant(users.id(), id)));
    }

    @PostMapping("/sessions/{id}/realtime/connections/{connectionId}/reconnect")
    public ResponseEntity<ApiResponse<Map<String, Object>>> reconnect(@PathVariable UUID id, @PathVariable UUID connectionId) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .body(ApiResponse.success("Đã cấp quyền kết nối lại Live", sessions.reconnect(users.id(), id, connectionId)));
    }

    @PostMapping("/sessions/{id}/realtime/connections/{connectionId}/resume")
    public ResponseEntity<ApiResponse<Map<String, Object>>> resume(@PathVariable UUID id, @PathVariable UUID connectionId) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .body(ApiResponse.success("Đã cấp quyền kết nối lại", sessions.resume(users.id(), id, connectionId)));
    }

    @PostMapping("/sessions/{id}/realtime/connections/{connectionId}/events")
    public ApiResponse<Map<String, Object>> events(@PathVariable UUID id, @PathVariable UUID connectionId, @RequestBody EventBatch body) {
        return ApiResponse.success("Đã nhận sự kiện", sessions.events(users.id(), id, connectionId, body.events()));
    }

    @PostMapping("/sessions/{id}/realtime/connections/{connectionId}/heartbeat")
    public ApiResponse<Map<String, Object>> heartbeat(@PathVariable UUID id, @PathVariable UUID connectionId) {
        return ApiResponse.success("Đã ghi nhận kết nối", sessions.heartbeat(users.id(), id, connectionId));
    }

    @PostMapping("/sessions/{id}/fallback")
    public ApiResponse<Map<String, Object>> fallback(@PathVariable UUID id) {
        return ApiResponse.success("Đã chuyển sang luyện theo lượt", sessions.fallback(users.id(), id));
    }

    @PostMapping("/sessions/{id}/realtime/return")
    public ApiResponse<Map<String, Object>> returnToRealtime(@PathVariable UUID id) {
        return ApiResponse.success("Đã chuyển lại chế độ nói", sessions.returnToRealtime(users.id(), id));
    }

    @PostMapping(value = "/sessions/{id}/transcriptions", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<Map<String, Object>> transcribe(@PathVariable UUID id, @RequestHeader("Idempotency-Key") String key, @RequestParam MultipartFile audio) throws java.io.IOException {
        return ApiResponse.success("Đã nhận dạng giọng nói", sessions.transcribe(users.id(), id, key, audio.getBytes(), audio.getContentType()));
    }

    @PostMapping("/sessions/{id}/answers")
    public ApiResponse<Map<String, Object>> answer(@PathVariable UUID id, @RequestHeader("Idempotency-Key") String key, @Valid @RequestBody Answer body) {
        return ApiResponse.success("Đã lưu lượt nói", sessions.answer(users.id(), id, body.expectedVersion(), key, body.inputMode(), body.text(), body.transcriptionId()));
    }

    @PostMapping("/sessions/{id}/next-question")
    public ApiResponse<Map<String, Object>> nextQuestion(@PathVariable UUID id, @RequestBody NextQuestion body) {
        return ApiResponse.success("Đã chuyển câu hỏi", sessions.nextQuestion(users.id(), id, body.currentQuestionId()));
    }

    @PostMapping("/sessions/{id}/hint")
    public ApiResponse<Map<String, Object>> hint(@PathVariable UUID id) {
        return ApiResponse.success("Gợi ý từ nội dung phiên", sessions.hint(users.id(), id));
    }

    @GetMapping("/sessions/{id}/conversation")
    public ApiResponse<Map<String, Object>> conversation(@PathVariable UUID id) {
        return ApiResponse.success("Hội thoại", sessions.conversation(users.id(), id));
    }

    @PostMapping("/sessions/{id}/turns/{turnId}/audio")
    public ResponseEntity<byte[]> audio(@PathVariable UUID id, @PathVariable UUID turnId) {
        return ResponseEntity.ok().contentType(MediaType.valueOf("audio/mpeg"))
                .header(HttpHeaders.CACHE_CONTROL, "private, max-age=3600")
                .body(sessions.turnAudio(users.id(), id, turnId));
    }

    @PostMapping("/sessions/{id}/finish")
    public ApiResponse<Map<String, Object>> finish(@PathVariable UUID id, @RequestBody(required = false) Finish body) {
        return ApiResponse.success("Đã kết thúc phiên", sessions.finish(users.id(), id, body == null ? "USER" : body.reason(), body != null && body.syncIncomplete()));
    }

    @PostMapping("/sessions/{id}/cancel")
    public ApiResponse<Map<String, Object>> cancel(@PathVariable UUID id) {
        return ApiResponse.success("Đã hủy phiên", sessions.cancel(users.id(), id));
    }

    @GetMapping("/sessions/{id}/report")
    public ApiResponse<Map<String, Object>> report(@PathVariable UUID id) {
        return ApiResponse.success("Báo cáo luyện nói", reports.read(users.id(), id));
    }

    @PostMapping("/sessions/{id}/turns/{turnId}/correction")
    public ApiResponse<Map<String, Object>> correct(@PathVariable UUID id, @PathVariable UUID turnId, @RequestBody Correction body) {
        return ApiResponse.success("Đã lưu bản sửa, không ghi đè transcript gốc", sessions.correct(users.id(), id, turnId, body.text()));
    }

    @PostMapping("/sessions/{id}/report/retry")
    public ApiResponse<Map<String, Object>> retry(@PathVariable UUID id) {
        return ApiResponse.success("Đã yêu cầu tạo lại báo cáo", reports.retry(users.id(), id));
    }

    @DeleteMapping("/sessions/{id}")
    public ApiResponse<Void> delete(@PathVariable UUID id) {
        sessions.delete(users.id(), id);
        return ApiResponse.success("Đã xóa phiên");
    }

    public record Create(UUID scenarioId, String supportMode, @Min(300) @Max(900) int durationSeconds,
                         boolean ageConfirmed, String voiceName, String lessonMode, String level, String topic, String turnVoiceName) {}
    public record NextQuestion(String currentQuestionId) {}
    public record Answer(@Min(1) int expectedVersion, String inputMode, String text, UUID transcriptionId) {}
    public record Finish(String reason, boolean syncIncomplete) {}
    public record Correction(String text) {}
    public record EventBatch(List<SessionService.IncomingEvent> events) {}
}
