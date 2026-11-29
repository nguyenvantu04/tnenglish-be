package com.example.tnenglish.speakingservice;

import com.example.tnenglish.aicore.probe.ConnectionProbeResult;
import com.example.tnenglish.aicore.probe.ModelListResult;
import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.speakingservice.catalog.CatalogService;
import com.example.tnenglish.speakingservice.integration.SpeakingLlmGateway;
import com.example.tnenglish.speakingservice.integration.SpeakingRealtimeGateway;
import com.example.tnenglish.speakingservice.security.SpeakingPermission;
import com.example.tnenglish.speakingservice.security.SpeakingUser;
import com.example.tnenglish.speakingservice.session.SessionService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/admin/speaking")
public class AdminSpeakingController {
    private final SpeakingUser users;
    private final CatalogService catalog;
    private final SessionService sessions;
    private final com.example.tnenglish.speakingservice.operations.RuntimeSettingsService settings;
    private final com.example.tnenglish.speakingservice.operations.SpeakingStatistics statistics;
    private final SpeakingLlmGateway llm;
    private final SpeakingRealtimeGateway realtime;

    public AdminSpeakingController(SpeakingUser users, CatalogService catalog, SessionService sessions,
                                   com.example.tnenglish.speakingservice.operations.RuntimeSettingsService settings,
                                   com.example.tnenglish.speakingservice.operations.SpeakingStatistics statistics,
                                   SpeakingLlmGateway llm,
                                   SpeakingRealtimeGateway realtime) {
        this.users = users;
        this.catalog = catalog;
        this.sessions = sessions;
        this.settings = settings;
        this.statistics = statistics;
        this.llm = llm;
        this.realtime = realtime;
    }

    @GetMapping("/scenarios")
    public ApiResponse<?> list(@org.springframework.web.bind.annotation.RequestParam(required = false) Integer page,
                               @org.springframework.web.bind.annotation.RequestParam(defaultValue = "20") int size,
                               @org.springframework.web.bind.annotation.RequestParam(required = false) String status,
                               @org.springframework.web.bind.annotation.RequestParam(required = false) String level,
                               @org.springframework.web.bind.annotation.RequestParam(required = false) Long topicId,
                               @org.springframework.web.bind.annotation.RequestParam(required = false) String lessonMode,
                               @org.springframework.web.bind.annotation.RequestParam(required = false) String q) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        return ApiResponse.success("Danh sách tình huống", page == null
                ? catalog.adminFiltered(status, level, topicId, lessonMode, q)
                : catalog.adminPage(status, level, topicId, lessonMode, q, page, size));
    }

    @GetMapping("/scenarios/{id}")
    public ApiResponse<Map<String, Object>> one(@PathVariable UUID id) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        return ApiResponse.success("Bản nháp", catalog.adminOne(id));
    }

    @GetMapping("/scenarios/{id}/versions")
    public ApiResponse<List<Map<String, Object>>> versions(@PathVariable UUID id) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        return ApiResponse.success("Lịch sử phiên bản đã xuất bản", catalog.versions(id));
    }

    @PostMapping("/scenarios")
    public ApiResponse<Map<String, Object>> create(@Valid @RequestBody CatalogService.Draft body) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        return ApiResponse.success("Đã lưu bản nháp", catalog.saveDraft(users.id(), null, body));
    }

    @PostMapping("/scenarios/{id}")
    public ApiResponse<Map<String, Object>> update(@PathVariable UUID id, @Valid @RequestBody CatalogService.Draft body) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        return ApiResponse.success("Đã cập nhật bản nháp", catalog.saveDraft(users.id(), id, body));
    }

    @PostMapping("/scenarios/{id}/versions/{versionNo}/restore")
    public ApiResponse<Map<String, Object>> restore(@PathVariable UUID id, @PathVariable int versionNo,
                                                    @RequestBody Revision body) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        return ApiResponse.success("Đã khôi phục nội dung phiên bản vào bản nháp",
                catalog.restoreDraft(users.id(), id, versionNo, body.expectedRevision()));
    }

    @PostMapping("/scenarios/{id}/sandbox")
    public ResponseEntity<ApiResponse<Map<String, Object>>> sandbox(@PathVariable UUID id,
                                                                    @RequestHeader("Idempotency-Key") String key,
                                                                    @RequestBody(required = false) SandboxRequest body) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        String support = body == null ? "HINTS" : body.supportMode();
        int duration = body == null ? 300 : body.durationSeconds();
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success(
                "Đã tạo phiên sandbox thử nghiệm bản nháp",
                sessions.createSandbox(users.id(), id, support, duration, key)));
    }

    @PostMapping("/scenarios/{id}/publish")
    public ApiResponse<Map<String, Object>> publish(@PathVariable UUID id, @RequestBody Revision body) {
        users.requirePermission(SpeakingPermission.PUBLISH);
        return ApiResponse.success("Đã xuất bản phiên bản mới", catalog.publish(users.id(), id, body.expectedRevision()));
    }

    @PostMapping("/scenarios/{id}/clone")
    public ApiResponse<Map<String, Object>> clonePublished(@PathVariable UUID id) {
        users.requirePermission(SpeakingPermission.CONTENT_WRITE);
        return ApiResponse.success("Đã tạo bản nháp từ phiên bản đã xuất bản", catalog.clonePublished(users.id(), id));
    }

    @PostMapping("/scenarios/{id}/unpublish")
    public ApiResponse<Map<String, Object>> unpublish(@PathVariable UUID id, @RequestBody Revision body) {
        users.requirePermission(SpeakingPermission.PUBLISH);
        return ApiResponse.success("Đã ẩn bài luyện", catalog.unpublish(users.id(), id, body.expectedRevision()));
    }

    @PostMapping("/scenarios/{id}/archive")
    public ApiResponse<Map<String, Object>> archive(@PathVariable UUID id, @RequestBody Revision body) {
        users.requirePermission(SpeakingPermission.PUBLISH);
        return ApiResponse.success("Đã lưu trữ tình huống", catalog.archive(users.id(), id, body.expectedRevision()));
    }

    public record Revision(Integer expectedRevision) {}
    public record SandboxRequest(String supportMode, int durationSeconds) {}

    @GetMapping("/statistics")
    public ApiResponse<Map<String, Object>> statistics(
            @org.springframework.web.bind.annotation.RequestParam(required = false) java.time.LocalDate from,
            @org.springframework.web.bind.annotation.RequestParam(required = false) java.time.LocalDate to,
            @org.springframework.web.bind.annotation.RequestParam(required = false) UUID scenarioId,
            @org.springframework.web.bind.annotation.RequestParam(required = false) String mode,
            @org.springframework.web.bind.annotation.RequestParam(required = false) String lessonMode,
            @org.springframework.web.bind.annotation.RequestParam(required = false) String purpose,
            @org.springframework.web.bind.annotation.RequestParam(required = false) Integer scenarioVersion) {
        users.requirePermission(SpeakingPermission.OPS_READ);
        return ApiResponse.success("Thống kê tổng hợp, không gồm nội dung riêng tư",
                statistics.summary(from, to, scenarioId, mode, lessonMode, purpose, scenarioVersion));
    }

    @org.springframework.web.bind.annotation.PatchMapping("/settings")
    public ResponseEntity<ApiResponse<Map<String, Object>>> updateSettings(
            @RequestBody com.example.tnenglish.speakingservice.operations.RuntimeSettingsService.Patch patch) {
        users.requirePermission(SpeakingPermission.OPS_MANAGE);
        if (patch == null) {
            return ResponseEntity.badRequest().body(ApiResponse.error("Thiếu dữ liệu cấu hình.", 400));
        }
        settings.requireLocalTextEditable(patch);
        if (patch.expectedRevision() == null || patch.expectedRevision() != settings.current().getRowVersion())
            throw new com.example.tnenglish.common.exception.AppException(SpeakingErrorCode.REVISION_CONFLICT);
        if (!Boolean.TRUE.equals(patch.resetTextProvider()))
            com.example.tnenglish.common.ai.ProviderCredentialGuard.requireExplicitKey(patch.textBaseUrl(), settings.textBaseUrl(), patch.textApiKey());
        if (!Boolean.TRUE.equals(patch.resetRealtimeProvider()))
            com.example.tnenglish.common.ai.ProviderCredentialGuard.requireExplicitKey(patch.realtimeBaseUrl(), settings.realtimeBaseUrl(), patch.realtimeApiKey());
        // Verify-before-Save: reject stale revisions/credential changes before sending requests.
        if (!Boolean.TRUE.equals(patch.resetTextProvider()) && !Boolean.TRUE.equals(patch.clearTextApiKey())) {
            boolean textChanged = (patch.textApiKey() != null && !patch.textApiKey().isBlank())
                    || (patch.textBaseUrl() != null && !patch.textBaseUrl().strip().equals(settings.textBaseUrl()))
                    || (patch.textModel() != null && !patch.textModel().strip().equals(settings.textModel()));
            if (textChanged) {
                String candUrl = patch.textBaseUrl() != null ? patch.textBaseUrl().strip() : settings.textBaseUrl();
                String candModel = patch.textModel() != null ? patch.textModel().strip() : settings.textModel();
                String candKey = (patch.textApiKey() != null && !patch.textApiKey().isBlank())
                        ? patch.textApiKey().strip() : settings.textApiKey();
                if (!candUrl.isBlank() || !candModel.isBlank() || !candKey.isBlank()) {
                    var probe = llm.testConnection(candUrl, candKey, candModel);
                    if (!probe.ok()) {
                        String code = probe.errorCode().isBlank() ? "" : "[" + probe.errorCode() + "] ";
                        return ResponseEntity.badRequest().body(ApiResponse.error(
                                "Không thể lưu AI chấm điểm — kiểm tra kết nối thất bại: " + code + probe.errorMessage(), 400));
                    }
                }
            }
        }
        if (!Boolean.TRUE.equals(patch.resetRealtimeProvider())) {
            boolean rtChanged = (patch.realtimeApiKey() != null && !patch.realtimeApiKey().isBlank())
                    || (patch.realtimeBaseUrl() != null && !patch.realtimeBaseUrl().strip().equals(settings.realtimeBaseUrl()))
                    || (patch.realtimeModel() != null && !patch.realtimeModel().strip().equals(settings.realtimeModel()));
            if (rtChanged) {
                String candUrl = patch.realtimeBaseUrl() != null ? patch.realtimeBaseUrl().strip() : settings.realtimeBaseUrl();
                String candModel = patch.realtimeModel() != null ? patch.realtimeModel().strip() : settings.realtimeModel();
                String candKey = (patch.realtimeApiKey() != null && !patch.realtimeApiKey().isBlank())
                        ? patch.realtimeApiKey().strip() : settings.realtimeApiKey();
                if (!candUrl.isBlank() || !candModel.isBlank() || !candKey.isBlank()) {
                    var probe = realtime.testConnection(candUrl, candKey, candModel);
                    if (!probe.ok()) {
                        String code = probe.errorCode().isBlank() ? "" : "[" + probe.errorCode() + "] ";
                        return ResponseEntity.badRequest().body(ApiResponse.error(
                                "Không thể lưu AI Realtime — kiểm tra thất bại: " + code + probe.errorMessage(), 400));
                    }
                }
            }
        }
        return ResponseEntity.ok(ApiResponse.success("Đã cập nhật cấu hình vận hành",
                settings.update(users.id(), patch, users.grantedPermissions())));
    }

    @PostMapping("/settings/test-llm")
    public ApiResponse<ConnectionProbeResult> testLlm(
            @RequestBody(required = false) TestLlmRequest body) {
        users.requirePermission(SpeakingPermission.OPS_MANAGE);
        var resolved = settings.resolveTextProvider(
                body == null ? null : body.textBaseUrl(),
                body == null ? null : body.textApiKey(),
                body == null ? null : body.textModel());
        var result = llm.testConnection(resolved.baseUrl(), resolved.apiKey(), resolved.model());
        return ApiResponse.success(result.ok() ? "Kết nối provider thành công" : "Kết nối provider thất bại", result);
    }

    @PostMapping("/settings/fetch-models")
    public ApiResponse<ModelListResult> fetchModels(
            @RequestBody(required = false) FetchModelsRequest body) {
        users.requirePermission(SpeakingPermission.OPS_MANAGE);
        var resolved = settings.resolveTextProvider(
                body == null ? null : body.textBaseUrl(),
                body == null ? null : body.textApiKey(),
                null);
        var result = llm.fetchModels(resolved.baseUrl(), resolved.apiKey());
        return ApiResponse.success(result.ok() ? "Đã tải danh sách model" : "Không tải được danh sách model", result);
    }

    @PostMapping("/settings/test-realtime")
    public ApiResponse<ConnectionProbeResult> testRealtime(
            @RequestBody(required = false) TestRealtimeRequest body) {
        users.requirePermission(SpeakingPermission.OPS_MANAGE);
        var resolved = settings.resolveRealtimeProvider(
                body == null ? null : body.realtimeBaseUrl(),
                body == null ? null : body.realtimeApiKey(),
                body == null ? null : body.realtimeModel());
        var result = realtime.testConnection(resolved.baseUrl(), resolved.apiKey(), resolved.model());
        return ApiResponse.success(result.ok() ? "Kết nối Gemini Live thành công" : "Kết nối Gemini Live thất bại", result);
    }

    @PostMapping("/settings/fetch-realtime-models")
    public ApiResponse<ModelListResult> fetchRealtimeModels(
            @RequestBody(required = false) FetchRealtimeModelsRequest body) {
        users.requirePermission(SpeakingPermission.OPS_MANAGE);
        var resolved = settings.resolveRealtimeProvider(
                body == null ? null : body.realtimeBaseUrl(),
                body == null ? null : body.realtimeApiKey(),
                null);
        var result = realtime.fetchModels(resolved.baseUrl(), resolved.apiKey());
        return ApiResponse.success(result.ok() ? "Đã tải danh sách model Gemini Live" : "Không tải được model Gemini Live", result);
    }

    @org.springframework.web.bind.annotation.ExceptionHandler(org.springframework.web.server.ResponseStatusException.class)
    public ResponseEntity<Map<String,Object>> settingsFailure(org.springframework.web.server.ResponseStatusException ex) {
        return ResponseEntity.status(ex.getStatusCode()).body(Map.of("message",ex.getReason()==null?"AI_SETTINGS_INVALID":ex.getReason()));
    }

    public record TestLlmRequest(String textBaseUrl, String textModel, String textApiKey) {}
    public record FetchModelsRequest(String textBaseUrl, String textApiKey) {}
    public record TestRealtimeRequest(String realtimeBaseUrl, String realtimeModel, String realtimeApiKey) {}
    public record FetchRealtimeModelsRequest(String realtimeBaseUrl, String realtimeApiKey) {}

    @GetMapping({"/operations", "/settings"})
    public ApiResponse<Map<String, Object>> operations() {
        users.requirePermission(SpeakingPermission.OPS_READ);
        return ApiResponse.success("Trạng thái vận hành", settings.view(users.grantedPermissions(),
                users.hasPermission(SpeakingPermission.OPS_MANAGE)));
    }
}
