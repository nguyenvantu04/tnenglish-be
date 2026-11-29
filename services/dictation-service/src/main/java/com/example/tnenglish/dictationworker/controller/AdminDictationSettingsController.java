package com.example.tnenglish.dictationworker.controller;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.dictationworker.operations.DictationRuntimeSettingsService;
import com.example.tnenglish.dictationworker.operations.DictationSttProbeService;
import com.example.tnenglish.dictationworker.util.CurrentUserIdProvider;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/**
 * API quản trị cấu hình AI và xử lý media cho Chính tả (STT OpenAI-compatible, Wav2Vec2, yt-dlp).
 * Áp dụng Verify-before-Save nghiêm ngặt: mọi thay đổi STT đều phải vượt qua bài test gửi WAV
 * thật lên {@code /audio/transcriptions} với {@code verbose_json + segments[]} trước khi lưu DB.
 */
@RestController
@RequestMapping("/admin/dictation-lessons/settings")
@PreAuthorize("hasRole('ADMIN')")
public class AdminDictationSettingsController {

    private final DictationRuntimeSettingsService settings;
    private final DictationSttProbeService probeService;
    private final CurrentUserIdProvider currentUserProvider;

    public AdminDictationSettingsController(
            DictationRuntimeSettingsService settings,
            DictationSttProbeService probeService,
            CurrentUserIdProvider currentUserProvider) {
        this.settings = settings;
        this.probeService = probeService;
        this.currentUserProvider = currentUserProvider;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<Map<String, Object>>> getSettings() {
        return ResponseEntity.ok(ApiResponse.success("Cấu hình xử lý Chính tả", settings.view()));
    }

    @PatchMapping
    public ResponseEntity<ApiResponse<Map<String, Object>>> updateSettings(
            @RequestBody(required = false) DictationRuntimeSettingsService.Patch patch) {
        if (patch == null) {
            return ResponseEntity.badRequest().body(ApiResponse.error("Thiếu dữ liệu cấu hình.", 400));
        }

        if (patch.expectedRevision()==null || patch.expectedRevision()!=settings.current().getRowVersion())
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,"AI_SETTINGS_REVISION_CONFLICT");
        // Verify-before-Save: chặn model không hỗ trợ STT verbose_json hoặc key/URL sai TRƯỚC KHI lưu.
        if (!Boolean.TRUE.equals(patch.resetSttProvider()) && !Boolean.TRUE.equals(patch.clearSttApiKey())) {
            boolean sttChanged = (patch.sttApiKey() != null && !patch.sttApiKey().isBlank())
                    || (patch.sttBaseUrl() != null && !patch.sttBaseUrl().strip().equals(settings.sttBaseUrl()))
                    || (patch.sttModel() != null && !patch.sttModel().strip().equals(settings.sttModel()));
            if (sttChanged) {
                var candidate = settings.resolveSttCandidate(patch.sttBaseUrl(), patch.sttApiKey(), patch.sttModel());
                var probe = probeService.testSttTranscription(
                        candidate.baseUrl(), candidate.apiKey(), candidate.model());
                if (!probe.ok() || !probe.supportsVerboseJson() || !probe.supportsSegments()) {
                    String code = probe.errorCode().isBlank() ? "" : "[" + probe.errorCode() + "] ";
                    return ResponseEntity.badRequest().body(ApiResponse.error(
                            "Không thể lưu model STT — kiểm tra năng lực thất bại: " + code + probe.errorMessage(),
                            400));
                }
            }
        }

        String actor = currentUserProvider.getCurrentUserId();
        return ResponseEntity.ok(ApiResponse.success("Đã cập nhật cấu hình Chính tả", settings.update(actor, patch)));
    }

    @PostMapping("/fetch-models")
    public ResponseEntity<ApiResponse<DictationSttProbeService.SttModelListResult>> fetchModels(
            @RequestBody(required = false) SttProbeRequest body) {
        var resolved = settings.resolveSttCandidate(
                body == null ? null : body.sttBaseUrl(),
                body == null ? null : body.sttApiKey(),
                null);
        var result = probeService.fetchSttModels(resolved.baseUrl(), resolved.apiKey());
        return ResponseEntity.ok(ApiResponse.success(
                result.ok() ? "Đã tải danh sách model STT được hỗ trợ" : "Không tải được danh sách model STT",
                result));
    }

    @PostMapping("/test-stt")
    public ResponseEntity<ApiResponse<DictationSttProbeService.SttProbeResult>> testStt(
            @RequestBody(required = false) SttProbeRequest body) {
        var resolved = settings.resolveSttCandidate(
                body == null ? null : body.sttBaseUrl(),
                body == null ? null : body.sttApiKey(),
                body == null ? null : body.sttModel());
        var result = probeService.testSttTranscription(resolved.baseUrl(), resolved.apiKey(), resolved.model());
        return ResponseEntity.ok(ApiResponse.success(
                result.ok() ? "Model STT tương thích với Chính tả" : "Model STT không tương thích hoặc lỗi kết nối",
                result));
    }

    @PostMapping("/test-ytdlp")
    public ResponseEntity<ApiResponse<DictationSttProbeService.YtDlpProbeResult>> testYtDlp(
            @RequestBody(required = false) YtDlpProbeRequest body) {
        String cookiesFile = body != null && body.ytdlpCookiesFile() != null
                ? body.ytdlpCookiesFile() : settings.ytdlpCookiesFile();
        String browser = body != null && body.ytdlpCookiesFromBrowser() != null
                ? body.ytdlpCookiesFromBrowser() : settings.ytdlpCookiesFromBrowser();
        String potUrl = body != null && body.ytdlpPotProviderUrl() != null
                ? body.ytdlpPotProviderUrl() : settings.ytdlpPotProviderUrl();

        var result = probeService.testYtDlpEnvironment(
                settings.ytDlpPath(), settings.ytDlpJsRuntimes(), cookiesFile, browser, potUrl);
        return ResponseEntity.ok(ApiResponse.success(
                result.ok() ? "Môi trường yt-dlp sẵn sàng" : "Môi trường yt-dlp có vấn đề cần kiểm tra",
                result));
    }

    @ExceptionHandler(org.springframework.web.server.ResponseStatusException.class)
    public ResponseEntity<Map<String,Object>> settingsFailure(org.springframework.web.server.ResponseStatusException ex) {
        return ResponseEntity.status(ex.getStatusCode()).body(Map.of("message",ex.getReason()==null?"AI_SETTINGS_INVALID":ex.getReason()));
    }

    public record SttProbeRequest(String sttBaseUrl, String sttApiKey, String sttModel) {
    }

    public record YtDlpProbeRequest(String ytdlpCookiesFile, String ytdlpCookiesFromBrowser, String ytdlpPotProviderUrl) {
    }
}
