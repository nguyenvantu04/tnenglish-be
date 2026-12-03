package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.entity.DictationRuntimeSettingsEntity;
import com.example.tnenglish.listening.entity.DictationSettingsAuditEntity;
import com.example.tnenglish.listening.repository.DictationRuntimeSettingsRepository;
import com.example.tnenglish.listening.repository.DictationSettingsAuditRepository;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.listening.exception.DictationErrorCode;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Kết hợp cấu hình mặc định từ {@code application.yaml}/env với bản ghi đè trong DB (id = 1)
 * cho dịch vụ Chính tả: STT OpenAI-compatible, Wav2Vec2 Forced Alignment và yt-dlp chống chặn.
 */
@Service
public class DictationRuntimeSettingsService {
    private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
    @org.springframework.beans.factory.annotation.Autowired
    void useRegistry(@org.springframework.beans.factory.annotation.Qualifier("dictationRegistry") com.example.tnenglish.common.ai.AiConnectionRegistry registry) { this.registry=registry; }
    public boolean sharedSttSelected() { return registry!=null && registry.resolve("dictation.stt")!=null; }

    private static final Logger log = LoggerFactory.getLogger(DictationRuntimeSettingsService.class);
    private static final Set<String> ALLOWED_BROWSERS = Set.of(
            "chrome", "edge", "firefox", "brave", "chromium", "opera", "vivaldi", "safari");
    private static final Set<String> ALLOWED_PROXY_SCHEMES = Set.of(
            "http", "https", "socks4", "socks5", "socks5h");

    private final DictationRuntimeSettingsRepository repository;
    private final DictationSettingsAuditRepository audits;

    // Mặc định từ application.yaml / biến môi trường
    private final String defaultSttBaseUrl;
    private final String defaultSttApiKey;
    private final String defaultSttModel;
    private final boolean defaultForcedAlignmentEnabled;
    private final Path forcedAlignmentModelPath;
    private final boolean forcedAlignmentAutoDownload;
    private final String ytDlpPath;
    private final String ytDlpJsRuntimes;
    private final String ytDlpRemoteComponents;
    private final String defaultCookiesFile;
    private final String defaultCookiesFromBrowser;
    private final String defaultProxy;
    private final String defaultPotProviderUrl;
    private final String defaultPlayerClients;
    private final boolean defaultForceIpv4;
    private final double defaultSleepRequests;

    public DictationRuntimeSettingsService(
            DictationRuntimeSettingsRepository repository,
            DictationSettingsAuditRepository audits,
            @Value("${app.dictation.groq-api-url:https://api.groq.com/openai/v1/audio/transcriptions}") String defaultGroqApiUrl,
            @Value("${app.dictation.groq-api-key:}") String defaultGroqApiKey,
            @Value("${app.dictation.groq-model:whisper-large-v3-turbo}") String defaultGroqModel,
            @Value("${app.dictation.forced-alignment.enabled:true}") boolean defaultForcedAlignmentEnabled,
            @Value("${app.dictation.forced-alignment.model-path:./models/wav2vec2-base-960h-quantized.onnx}") String forcedAlignmentModelPath,
            @Value("${app.dictation.forced-alignment.auto-download:true}") boolean forcedAlignmentAutoDownload,
            @Value("${app.dictation.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.dictation.yt-dlp.js-runtimes:deno}") String ytDlpJsRuntimes,
            @Value("${app.dictation.yt-dlp.remote-components:ejs:github}") String ytDlpRemoteComponents,
            @Value("${app.dictation.yt-dlp.cookies-file:}") String defaultCookiesFile,
            @Value("${app.dictation.yt-dlp.cookies-from-browser:}") String defaultCookiesFromBrowser,
            @Value("${app.dictation.yt-dlp.proxy:}") String defaultProxy,
            @Value("${app.dictation.yt-dlp.pot-provider-url:}") String defaultPotProviderUrl,
            @Value("${app.dictation.yt-dlp.player-clients:}") String defaultPlayerClients,
            @Value("${app.dictation.yt-dlp.force-ipv4:true}") boolean defaultForceIpv4,
            @Value("${app.dictation.yt-dlp.sleep-requests:1}") double defaultSleepRequests) {
        this.repository = repository;
        this.audits = audits;
        this.defaultSttBaseUrl = normalizeDefaultBaseUrl(defaultGroqApiUrl);
        this.defaultSttApiKey = trimOrEmpty(defaultGroqApiKey);
        this.defaultSttModel = trimOrEmpty(defaultGroqModel).isEmpty() ? "whisper-large-v3-turbo" : defaultGroqModel.trim();
        this.defaultForcedAlignmentEnabled = defaultForcedAlignmentEnabled;
        this.forcedAlignmentModelPath = Paths.get(forcedAlignmentModelPath).toAbsolutePath().normalize();
        this.forcedAlignmentAutoDownload = forcedAlignmentAutoDownload;
        this.ytDlpPath = trimOrEmpty(ytDlpPath).isEmpty() ? "yt-dlp" : ytDlpPath.trim();
        this.ytDlpJsRuntimes = trimOrEmpty(ytDlpJsRuntimes);
        this.ytDlpRemoteComponents = trimOrEmpty(ytDlpRemoteComponents);
        this.defaultCookiesFile = trimOrEmpty(defaultCookiesFile);
        this.defaultCookiesFromBrowser = trimOrEmpty(defaultCookiesFromBrowser);
        this.defaultProxy = trimOrEmpty(defaultProxy);
        this.defaultPotProviderUrl = trimOrEmpty(defaultPotProviderUrl);
        this.defaultPlayerClients = trimOrEmpty(defaultPlayerClients);
        this.defaultForceIpv4 = defaultForceIpv4;
        this.defaultSleepRequests = Math.max(0.0, defaultSleepRequests);
    }

    public DictationRuntimeSettingsEntity current() {
        try {
            return repository.findById(1).orElseGet(DictationRuntimeSettingsEntity::new);
        } catch (Exception e) {
            log.debug("Không đọc được bảng dictation_runtime_settings ({}), dùng cấu hình mặc định", e.getMessage());
            return new DictationRuntimeSettingsEntity();
        }
    }

    // ===== Effective STT settings =====

    public String sttBaseUrl() {
        var selected=registry==null?null:registry.resolve("dictation.stt");
        if(selected!=null) return selected.baseUrl();
        String dbVal = current().getSttBaseUrl();
        return notBlank(dbVal) ? dbVal.strip() : defaultSttBaseUrl;
    }

    public String sttTranscriptionsUrl() {
        return sttBaseUrl() + "/audio/transcriptions";
    }

    public String sttModel() {
        var selected=registry==null?null:registry.resolve("dictation.stt");
        if(selected!=null) return selected.model();
        String dbVal = current().getSttModel();
        return notBlank(dbVal) ? dbVal.strip() : defaultSttModel;
    }

    public String sttApiKey() {
        var selected=registry==null?null:registry.resolve("dictation.stt");
        if(selected!=null) return selected.apiKey();
        String dbVal = current().getSttApiKey();
        return notBlank(dbVal) ? dbVal.strip() : defaultSttApiKey;
    }

    public boolean sttConfigured() {
        boolean keyOk = !sttApiKey().isBlank() || DictationSttProbeService.isLocalBaseUrl(sttBaseUrl());
        return !sttBaseUrl().isBlank() && !sttModel().isBlank() && keyOk;
    }

    public boolean sttDefaultConfigured() {
        boolean keyOk = !defaultSttApiKey.isBlank() || DictationSttProbeService.isLocalBaseUrl(defaultSttBaseUrl);
        return !defaultSttBaseUrl.isBlank() && !defaultSttModel.isBlank() && keyOk;
    }

    public boolean sttHasDbOverride() {
        DictationRuntimeSettingsEntity row = current();
        return notBlank(row.getSttBaseUrl()) || notBlank(row.getSttModel()) || notBlank(row.getSttApiKey());
    }

    public String sttKeySource() {
        if(sharedSttSelected()) return "SHARED";
        if (notBlank(current().getSttApiKey())) return "DB";
        if (!defaultSttApiKey.isBlank()) return "CONFIG";
        return "NONE";
    }

    public String sttProviderSource() {
        if(sharedSttSelected()) return "SHARED";
        if (!sttConfigured()) return "NONE";
        return sttHasDbOverride() ? "DB" : "CONFIG";
    }

    public SttCandidate resolveSttCandidate(String baseUrl, String apiKey, String model) {
        com.example.tnenglish.common.ai.ProviderCredentialGuard.requireExplicitKey(baseUrl, sttBaseUrl(), apiKey);
        String resolvedUrl = notBlank(baseUrl) ? baseUrl.strip() : sttBaseUrl();
        String resolvedKey = notBlank(apiKey) ? apiKey.strip() : sttApiKey();
        String resolvedModel = notBlank(model) ? model.strip() : sttModel();
        return new SttCandidate(resolvedUrl, resolvedKey, resolvedModel);
    }

    // ===== Effective Forced Alignment settings =====

    public boolean forcedAlignmentEnabled() {
        Boolean override = current().getForcedAlignmentEnabled();
        return override != null ? override : defaultForcedAlignmentEnabled;
    }

    // ===== Effective yt-dlp settings =====

    public String ytDlpPath() { return ytDlpPath; }
    public String ytDlpJsRuntimes() { return ytDlpJsRuntimes; }
    public String ytDlpRemoteComponents() { return ytDlpRemoteComponents; }

    public String ytdlpCookiesFile() {
        String dbVal = current().getYtdlpCookiesFile();
        return dbVal != null ? dbVal.strip() : defaultCookiesFile;
    }

    public String ytdlpCookiesFromBrowser() {
        String dbVal = current().getYtdlpCookiesFromBrowser();
        return dbVal != null ? dbVal.strip() : defaultCookiesFromBrowser;
    }

    public String ytdlpProxy() {
        String dbVal = current().getYtdlpProxy();
        return dbVal != null ? dbVal.strip() : defaultProxy;
    }

    public String ytdlpPotProviderUrl() {
        String dbVal = current().getYtdlpPotProviderUrl();
        return dbVal != null ? dbVal.strip() : defaultPotProviderUrl;
    }

    public String ytdlpPlayerClients() {
        String dbVal = current().getYtdlpPlayerClients();
        return dbVal != null ? dbVal.strip() : defaultPlayerClients;
    }

    public boolean ytdlpForceIpv4() {
        Boolean override = current().getYtdlpForceIpv4();
        return override != null ? override : defaultForceIpv4;
    }

    public double ytdlpSleepRequests() {
        Double override = current().getYtdlpSleepRequests();
        return override != null ? Math.max(0.0, override) : defaultSleepRequests;
    }

    public boolean ytdlpHasDbOverride() {
        DictationRuntimeSettingsEntity row = current();
        return row.getYtdlpCookiesFile() != null
                || row.getYtdlpCookiesFromBrowser() != null
                || row.getYtdlpProxy() != null
                || row.getYtdlpPotProviderUrl() != null
                || row.getYtdlpPlayerClients() != null
                || row.getYtdlpForceIpv4() != null
                || row.getYtdlpSleepRequests() != null;
    }

    @Transactional("dictationTransactions")
    public Map<String, Object> update(String actor, Patch patch) {
        if (patch != null && sharedSttSelected() && (patch.sttBaseUrl()!=null || patch.sttModel()!=null || patch.sttApiKey()!=null
                || Boolean.TRUE.equals(patch.resetSttProvider()) || Boolean.TRUE.equals(patch.clearSttApiKey())))
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,"AI_STT_MANAGED_CENTRALLY");
        if (patch == null) {
            throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID, "Thiếu dữ liệu cấu hình.");
        }
        DictationRuntimeSettingsEntity entity = repository.findById(1).orElseGet(() -> {
            DictationRuntimeSettingsEntity created = new DictationRuntimeSettingsEntity();
            created.setId(1);
            return created;
        });
        if (patch.expectedRevision() == null || patch.expectedRevision() != entity.getRowVersion()) {
            throw new AppException(DictationErrorCode.DICTATION_SETTINGS_CONFLICT);
        }

        if (!Boolean.TRUE.equals(patch.resetSttProvider()))
            com.example.tnenglish.common.ai.ProviderCredentialGuard.requireExplicitKey(patch.sttBaseUrl(), sttBaseUrl(), patch.sttApiKey());
        boolean sttKeyChanged = false;
        if (Boolean.TRUE.equals(patch.resetSttProvider())) {
            entity.setSttBaseUrl(null);
            entity.setSttModel(null);
            entity.setSttApiKey(null);
            sttKeyChanged = true;
        } else {
            if (patch.sttBaseUrl() != null) {
                String trimmed = patch.sttBaseUrl().strip();
                if (trimmed.isEmpty()) {
                    entity.setSttBaseUrl(null);
                } else {
                    try {
                        entity.setSttBaseUrl(DictationSttProbeService.normalizeAndValidateBaseUrl(trimmed));
                    } catch (IllegalArgumentException ex) {
                        throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID, ex.getMessage());
                    }
                }
            }
            if (patch.sttModel() != null) {
                String trimmed = patch.sttModel().strip();
                if (trimmed.length() > 120 || trimmed.chars().anyMatch(Character::isISOControl)) {
                    throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID, "Tên model STT không hợp lệ.");
                }
                entity.setSttModel(trimmed.isEmpty() ? null : trimmed);
            }
            if (Boolean.TRUE.equals(patch.clearSttApiKey())) {
                entity.setSttApiKey(null);
                sttKeyChanged = true;
            } else if (patch.sttApiKey() != null && !patch.sttApiKey().isBlank()) {
                String trimmed = patch.sttApiKey().strip();
                if (trimmed.length() > 500 || trimmed.chars().anyMatch(Character::isISOControl)) {
                    throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID, "API Key không hợp lệ.");
                }
                entity.setSttApiKey(trimmed);
                sttKeyChanged = true;
            }
        }

        if (patch.forcedAlignmentEnabled() != null) {
            entity.setForcedAlignmentEnabled(patch.forcedAlignmentEnabled());
        }

        if (Boolean.TRUE.equals(patch.resetYtDlp())) {
            entity.setYtdlpCookiesFile(null);
            entity.setYtdlpCookiesFromBrowser(null);
            entity.setYtdlpProxy(null);
            entity.setYtdlpPotProviderUrl(null);
            entity.setYtdlpPlayerClients(null);
            entity.setYtdlpForceIpv4(null);
            entity.setYtdlpSleepRequests(null);
        } else {
            applyYtDlpPatch(entity, patch);
        }

        entity.setUpdatedBy(actor);
        entity.setUpdatedAt(Instant.now());
        repository.saveAndFlush(entity);

        DictationSettingsAuditEntity audit = new DictationSettingsAuditEntity();
        audit.setId(UUID.randomUUID());
        audit.setActorId(actor == null || actor.isBlank() ? "admin" : actor);
        audit.setAction("SETTINGS_UPDATE");
        audit.setDetail("sttHost=" + DictationSttProbeService.hostOf(sttBaseUrl())
                + ",sttModel=" + sttModel()
                + ",sttKeyChanged=" + sttKeyChanged
                + ",forcedAlignment=" + forcedAlignmentEnabled()
                + ",ytBrowser=" + ytdlpCookiesFromBrowser()
                + ",ytIpv4=" + ytdlpForceIpv4()
                + ",ytSleep=" + ytdlpSleepRequests());
        audit.setCreatedAt(entity.getUpdatedAt());
        audits.save(audit);

        return view();
    }

    private void applyYtDlpPatch(DictationRuntimeSettingsEntity entity, Patch patch) {
        if (patch.ytdlpCookiesFromBrowser() != null) {
            String browser = patch.ytdlpCookiesFromBrowser().strip().toLowerCase(Locale.ROOT);
            if (!browser.isEmpty() && !ALLOWED_BROWSERS.contains(browser)) {
                throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID,
                        "Trình duyệt lấy cookies không được hỗ trợ (chấp nhận: chrome, edge, firefox, brave, chromium, opera, vivaldi, safari).");
            }
            entity.setYtdlpCookiesFromBrowser(browser);
        }
        if (patch.ytdlpCookiesFile() != null) {
            String raw = patch.ytdlpCookiesFile().strip();
            if (!raw.isEmpty()) {
                if (raw.length() > 500 || raw.startsWith("-") || raw.contains("..")
                        || raw.chars().anyMatch(Character::isISOControl)) {
                    throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID,
                            "Đường dẫn file cookies không hợp lệ.");
                }
                Path path = Paths.get(raw).toAbsolutePath().normalize();
                if (!Files.isRegularFile(path) || !Files.isReadable(path)) {
                    throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID,
                            "Không tìm thấy hoặc không đọc được file cookies tại: " + path);
                }
            }
            entity.setYtdlpCookiesFile(raw);
        }
        if (patch.ytdlpProxy() != null) {
            String raw = patch.ytdlpProxy().strip();
            if (!raw.isEmpty()) {
                validateUriWithSchemes(raw, 300, ALLOWED_PROXY_SCHEMES,
                        "Proxy phải bắt đầu bằng http://, https:// hoặc socks5://.");
            }
            entity.setYtdlpProxy(raw);
        }
        if (patch.ytdlpPotProviderUrl() != null) {
            String raw = patch.ytdlpPotProviderUrl().strip();
            if (!raw.isEmpty()) {
                validateUriWithSchemes(raw, 300, Set.of("http", "https"),
                        "PO Token provider URL phải bắt đầu bằng http:// hoặc https://.");
            }
            entity.setYtdlpPotProviderUrl(raw);
        }
        if (patch.ytdlpPlayerClients() != null) {
            String raw = patch.ytdlpPlayerClients().strip().toLowerCase(Locale.ROOT);
            if (!raw.isEmpty() && (raw.length() > 120 || !raw.matches("^[a-z0-9_,]+$"))) {
                throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID,
                        "player_clients chỉ chấp nhận tên client cách nhau bằng dấu phẩy (vd: tv,web_safari,mweb).");
            }
            entity.setYtdlpPlayerClients(raw);
        }
        if (patch.ytdlpForceIpv4() != null) {
            entity.setYtdlpForceIpv4(patch.ytdlpForceIpv4());
        }
        if (patch.ytdlpSleepRequests() != null) {
            double val = patch.ytdlpSleepRequests();
            if (!Double.isFinite(val) || val < 0.0 || val > 10.0) {
                throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID,
                        "Thời gian giãn request yt-dlp phải nằm trong khoảng 0 đến 10 giây.");
            }
            entity.setYtdlpSleepRequests(val);
        }
    }

    public Map<String, Object> view() {
        DictationRuntimeSettingsEntity row = current();
        Path resolvedModel = resolvePresentModelPath();
        boolean modelPresent = resolvedModel != null;
        double modelSizeMb = 0.0;
        if (resolvedModel != null) {
            try {
                modelSizeMb = Math.round((Files.size(resolvedModel) / (1024.0 * 1024.0)) * 10.0) / 10.0;
            } catch (Exception ignored) {
                modelSizeMb = 0.0;
            }
        }

        Map<String, Object> body = new LinkedHashMap<>();
        // STT Provider
        body.put("sttBaseUrl", sttBaseUrl());
        body.put("sttModel", sttModel());
        body.put("sttProviderHost", DictationSttProbeService.hostOf(sttBaseUrl()));
        body.put("sttConfigured", sttConfigured());
        body.put("sttProviderSource", sttProviderSource());
        // Safe version metadata only; getters above already resolved this consumer's startup pin.
        body.put("sttConnectionId", registry == null || registry.pinnedConnectionId("dictation.stt") == null
                ? "" : registry.pinnedConnectionId("dictation.stt"));
        body.put("sttHasDbOverride", sttHasDbOverride());
        body.put("sttDefaultConfigured", sttDefaultConfigured());
        body.put("sttApiKeyConfigured", !sttApiKey().isBlank());
        body.put("sttApiKeySource", sttKeySource());
        body.put("sttLocalEndpoint", DictationSttProbeService.isLocalBaseUrl(sttBaseUrl()));
        body.put("secretsVisible", false);

        // Wav2Vec2 Forced Alignment
        body.put("forcedAlignmentEnabled", forcedAlignmentEnabled());
        body.put("forcedAlignmentModelPath", (resolvedModel != null ? resolvedModel : forcedAlignmentModelPath).toString());
        body.put("forcedAlignmentModelPresent", modelPresent);
        body.put("forcedAlignmentModelSizeMb", modelSizeMb);
        body.put("forcedAlignmentAutoDownload", forcedAlignmentAutoDownload);

        // yt-dlp Anti-Bot
        body.put("ytdlpCookiesFile", ytdlpCookiesFile());
        body.put("ytdlpCookiesFromBrowser", ytdlpCookiesFromBrowser());
        body.put("ytdlpProxy", ytdlpProxy());
        body.put("ytdlpPotProviderUrl", ytdlpPotProviderUrl());
        body.put("ytdlpPlayerClients", ytdlpPlayerClients());
        body.put("ytdlpForceIpv4", ytdlpForceIpv4());
        body.put("ytdlpSleepRequests", ytdlpSleepRequests());
        body.put("ytdlpHasDbOverride", ytdlpHasDbOverride());
        body.put("ytdlpJsRuntimes", ytDlpJsRuntimes);
        body.put("supportedBrowsers", List.of("chrome", "edge", "firefox", "brave", "chromium", "opera", "vivaldi", "safari"));

        // Metadata
        body.put("updatedBy", row.getUpdatedBy());
        body.put("updatedAt", row.getUpdatedAt() == null ? null : row.getUpdatedAt().toString());
        body.put("revision", row.getRowVersion());
        return body;
    }

    private Path resolvePresentModelPath() {
        try {
            if (Files.isRegularFile(forcedAlignmentModelPath) && Files.size(forcedAlignmentModelPath) >= 10L * 1024 * 1024) {
                return forcedAlignmentModelPath;
            }
            Path fileName = forcedAlignmentModelPath.getFileName();
            if (fileName == null) return null;
            Path cwd = Paths.get("").toAbsolutePath().normalize();
            for (Path candidate : List.of(
                    cwd.resolve("models").resolve(fileName),
                    cwd.resolve("..").resolve("models").resolve(fileName).normalize(),
                    cwd.resolve("..").resolve("..").resolve("models").resolve(fileName).normalize())) {
                if (Files.isRegularFile(candidate) && Files.size(candidate) >= 10L * 1024 * 1024) {
                    return candidate;
                }
            }
        } catch (Exception ignored) {
            // ignore filesystem read errors
        }
        return null;
    }

    private static void validateUriWithSchemes(String raw, int maxLen, Set<String> schemes, String errorMessage) {
        if (raw.length() > maxLen || raw.startsWith("-") || raw.chars().anyMatch(Character::isISOControl)) {
            throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID, errorMessage);
        }
        try {
            URI uri = URI.create(raw);
            String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
            if (!schemes.contains(scheme) || uri.getHost() == null || uri.getHost().isBlank()) {
                throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID, errorMessage);
            }
        } catch (IllegalArgumentException ex) {
            throw new AppException(DictationErrorCode.DICTATION_SETTINGS_INVALID, errorMessage);
        }
    }

    private static String normalizeDefaultBaseUrl(String raw) {
        String trimmed = trimOrEmpty(raw);
        if (trimmed.isEmpty()) {
            return "https://api.groq.com/openai/v1";
        }
        if (trimmed.endsWith("/audio/transcriptions")) {
            trimmed = trimmed.substring(0, trimmed.length() - "/audio/transcriptions".length());
        }
        while (trimmed.endsWith("/")) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        return trimmed;
    }

    private static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }

    private static String trimOrEmpty(String value) {
        return value == null ? "" : value.trim();
    }

    public record SttCandidate(String baseUrl, String apiKey, String model) {
    }

    public record Patch(
            String sttBaseUrl,
            String sttModel,
            String sttApiKey,
            Boolean clearSttApiKey,
            Boolean resetSttProvider,
            Boolean forcedAlignmentEnabled,
            String ytdlpCookiesFile,
            String ytdlpCookiesFromBrowser,
            String ytdlpProxy,
            String ytdlpPotProviderUrl,
            String ytdlpPlayerClients,
            Boolean ytdlpForceIpv4,
            Double ytdlpSleepRequests,
            Boolean resetYtDlp,
            Integer expectedRevision
    ) {
    }
}
