package com.example.tnenglish.shadowingservice.catalog;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.mediacore.OpenAiSttProber;
import com.example.tnenglish.shadowingservice.operations.ShadowingAzureProbeService;
import com.example.tnenglish.shadowingservice.operations.ShadowingRuntimeSettingsService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/shadowing/admin/settings")
@PreAuthorize("hasRole('ADMIN')")
public class AdminShadowingSettingsController {

    private final ShadowingRuntimeSettingsService settings;
    private final ShadowingAzureProbeService azureProber;
    private final OpenAiSttProber sttProber = new OpenAiSttProber();

    public AdminShadowingSettingsController(
            ShadowingRuntimeSettingsService settings,
            ShadowingAzureProbeService azureProber) {
        this.settings = settings;
        this.azureProber = azureProber;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<Map<String, Object>>> getSettings() {
        return ResponseEntity.ok(ApiResponse.success("Cấu hình Shadowing", settings.view()));
    }

    @PatchMapping
    public ResponseEntity<ApiResponse<Map<String, Object>>> updateSettings(
            @RequestBody(required = false) ShadowingRuntimeSettingsService.Patch patch,
            Authentication auth) {
        if (patch == null) {
            return ResponseEntity.badRequest().body(ApiResponse.error("Thiếu dữ liệu cấu hình.", 400));
        }

        if (patch.expectedRevision()==null || patch.expectedRevision()!=settings.current().getRowVersion())
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,"AI_SETTINGS_REVISION_CONFLICT");
        // Verify-before-Save cho Azure Speech
        if (!Boolean.TRUE.equals(patch.resetAzure()) && !Boolean.TRUE.equals(patch.clearAzureKey())) {
            boolean azureChanged = (patch.azureSpeechKey() != null && !patch.azureSpeechKey().isBlank())
                    || (patch.azureRegion() != null && !patch.azureRegion().strip().isEmpty()
                    && !ShadowingRuntimeSettingsService.parseAzureRegion(patch.azureRegion()).equals(settings.azureRegion()));
            if (azureChanged) {
                var cand = settings.resolveAzureCandidate(patch.azureRegion(), patch.azureSpeechKey());
                var probe = azureProber.testAzureSpeech(cand.region(), cand.apiKey());
                if (!probe.ok()) {
                    return ResponseEntity.badRequest().body(ApiResponse.error(
                            "Chưa lưu được cấu hình Azure Speech: " + probe.message(), 400));
                }
            }
        }

        // Verify-before-Save cho Whisper STT
        if (!Boolean.TRUE.equals(patch.resetSttProvider()) && !Boolean.TRUE.equals(patch.clearSttApiKey())) {
            boolean sttChanged = (patch.sttApiKey() != null && !patch.sttApiKey().isBlank())
                    || (patch.sttBaseUrl() != null && !patch.sttBaseUrl().strip().equals(settings.sttBaseUrl()))
                    || (patch.sttModel() != null && !patch.sttModel().strip().equals(settings.sttModel()));
            if (sttChanged) {
                var cand = settings.resolveSttCandidate(patch.sttBaseUrl(), patch.sttApiKey(), patch.sttModel());
                var probe = sttProber.testSttTranscription(cand.baseUrl(), cand.apiKey(), cand.model());
                if (!probe.ok() || !probe.supportsVerboseJson() || !probe.supportsSegments()) {
                    return ResponseEntity.badRequest().body(ApiResponse.error(
                            "Chưa lưu được cấu hình nhận dạng giọng nói: " + probe.errorMessage(), 400));
                }
            }
        }

        String actor = auth == null ? "admin" : auth.getName();
        return ResponseEntity.ok(ApiResponse.success("Đã cập nhật cấu hình Shadowing", settings.update(actor, patch)));
    }

    @PostMapping("/test-azure")
    public ResponseEntity<ApiResponse<ShadowingAzureProbeService.AzureProbeResult>> testAzure(
            @RequestBody(required = false) AzureProbeRequest body) {
        var cand = settings.resolveAzureCandidate(
                body == null ? null : body.azureRegion(),
                body == null ? null : body.azureSpeechKey());
        var result = azureProber.testAzureSpeech(cand.region(), cand.apiKey());
        return ResponseEntity.ok(ApiResponse.success(
                result.ok() ? "Kết nối Azure Speech thành công" : "Kết nối Azure Speech thất bại",
                result));
    }

    @PostMapping("/fetch-models")
    public ResponseEntity<ApiResponse<OpenAiSttProber.SttModelListResult>> fetchModels(
            @RequestBody(required = false) SttProbeRequest body) {
        var cand = settings.resolveSttCandidate(
                body == null ? null : body.sttBaseUrl(),
                body == null ? null : body.sttApiKey(),
                null);
        var result = sttProber.fetchSttModels(cand.baseUrl(), cand.apiKey());
        return ResponseEntity.ok(ApiResponse.success(
                result.ok() ? "Đã tải danh sách model" : "Không tải được danh sách model",
                result));
    }

    @PostMapping("/test-stt")
    public ResponseEntity<ApiResponse<OpenAiSttProber.SttProbeResult>> testStt(
            @RequestBody(required = false) SttProbeRequest body) {
        var cand = settings.resolveSttCandidate(
                body == null ? null : body.sttBaseUrl(),
                body == null ? null : body.sttApiKey(),
                body == null ? null : body.sttModel());
        var result = sttProber.testSttTranscription(cand.baseUrl(), cand.apiKey(), cand.model());
        return ResponseEntity.ok(ApiResponse.success(
                result.ok() ? "Model tương thích" : "Model không tương thích",
                result));
    }

    @PostMapping("/test-ytdlp")
    public ResponseEntity<ApiResponse<OpenAiSttProber.YtDlpProbeResult>> testYtDlp(
            @RequestBody(required = false) YtDlpProbeRequest body) {
        String cookiesFile = body != null && body.ytdlpCookiesFile() != null
                ? body.ytdlpCookiesFile() : settings.ytdlpCookiesFile();
        String browser = body != null && body.ytdlpCookiesFromBrowser() != null
                ? body.ytdlpCookiesFromBrowser() : settings.ytdlpCookiesFromBrowser();
        String potUrl = body != null && body.ytdlpPotProviderUrl() != null
                ? body.ytdlpPotProviderUrl() : settings.ytdlpPotProviderUrl();
        var result = sttProber.testYtDlpEnvironment(
                settings.ytDlpPath(), settings.ytDlpJsRuntimes(), cookiesFile, browser, potUrl);
        return ResponseEntity.ok(ApiResponse.success(
                result.ok() ? "Sẵn sàng tải video" : "Cần kiểm tra lại cấu hình tải video",
                result));
    }

    @ExceptionHandler(org.springframework.web.server.ResponseStatusException.class)
    public ResponseEntity<Map<String,Object>> settingsFailure(org.springframework.web.server.ResponseStatusException ex) {
        return ResponseEntity.status(ex.getStatusCode()).body(Map.of("message",ex.getReason()==null?"AI_SETTINGS_INVALID":ex.getReason()));
    }

    public record AzureProbeRequest(String azureRegion, String azureSpeechKey) {}
    public record SttProbeRequest(String sttBaseUrl, String sttApiKey, String sttModel) {}
    public record YtDlpProbeRequest(String ytdlpCookiesFile, String ytdlpCookiesFromBrowser, String ytdlpPotProviderUrl) {}
}
