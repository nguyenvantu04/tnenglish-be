package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.entity.ShadowingRuntimeSettingsEntity;
import com.example.tnenglish.listening.entity.ShadowingSettingsAuditEntity;
import com.example.tnenglish.listening.repository.ShadowingRuntimeSettingsRepository;
import com.example.tnenglish.listening.repository.ShadowingSettingsAuditRepository;

import com.example.tnenglish.mediacore.MediaPipelineConfig;
import com.example.tnenglish.mediacore.OpenAiSttProber;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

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
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Kết hợp cấu hình mặc định trong application.yaml với bản ghi đè trong DB (id = 1)
 * cho Shadowing: Azure Pronunciation Assessment, Whisper STT, căn chỉnh âm vị và tải YouTube.
 */
@Service
public class ShadowingRuntimeSettingsService {
    private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
    @org.springframework.beans.factory.annotation.Autowired
    void useRegistry(@org.springframework.beans.factory.annotation.Qualifier("shadowingRegistry") com.example.tnenglish.common.ai.AiConnectionRegistry registry) { this.registry=registry; }
    public boolean sharedSttSelected() { return registry!=null && registry.resolve("shadowing.stt")!=null; }

    private static final Logger log = LoggerFactory.getLogger(ShadowingRuntimeSettingsService.class);
    private static final Pattern AZURE_REGION_PATTERN = Pattern.compile("^[a-z0-9]{3,32}$");
    private static final Pattern AZURE_HOST_REGION = Pattern.compile(
            "^([a-z0-9]{3,32})\\.(?:api\\.cognitive|stt\\.speech)\\.microsoft\\.com$");
    private static final Set<String> ALLOWED_BROWSERS = Set.of(
            "chrome", "edge", "firefox", "brave", "chromium", "opera", "vivaldi", "safari");
    private static final Set<String> ALLOWED_PROXY_SCHEMES = Set.of(
            "http", "https", "socks4", "socks5", "socks5h");

    private final ShadowingRuntimeSettingsRepository repository;
    private final ShadowingSettingsAuditRepository audits;

    // Defaults from application.yaml
    private final String defaultAzureRegion;
    private final String defaultAzureSpeechKey;
    private final String defaultSttBaseUrl;
    private final String defaultSttApiKey;
    private final String defaultSttModel;
    private final boolean defaultForcedAlignmentEnabled;
    private final Path forcedAlignmentModelPath;
    private final boolean forcedAlignmentAutoDownload;
    private final String ytDlpPath;
    private final String ffmpegPath;
    private final String ytDlpJsRuntimes;
    private final String ytDlpRemoteComponents;
    private final String defaultCookiesFile;
    private final String defaultCookiesFromBrowser;
    private final String defaultProxy;
    private final String defaultPotProviderUrl;
    private final String defaultPlayerClients;
    private final boolean defaultForceIpv4;
    private final double defaultSleepRequests;

    public ShadowingRuntimeSettingsService(
            ShadowingRuntimeSettingsRepository repository,
            ShadowingSettingsAuditRepository audits,
            @Value("${app.shadowing.azure-region:southeastasia}") String defaultAzureRegion,
            @Value("${app.shadowing.azure-speech-key:}") String defaultAzureSpeechKey,
            @Value("${app.shadowing.media.stt-api-url:https://api.groq.com/openai/v1/audio/transcriptions}") String defaultSttUrl,
            @Value("${app.shadowing.groq-api-key:}") String defaultSttApiKey,
            @Value("${app.shadowing.groq-model:whisper-large-v3-turbo}") String defaultSttModel,
            @Value("${app.shadowing.media.forced-alignment-enabled:true}") boolean defaultForcedAlignmentEnabled,
            @Value("${app.shadowing.media.forced-alignment-model:./models/wav2vec2-base-960h-quantized.onnx}") String forcedAlignmentModelPath,
            @Value("${app.shadowing.media.forced-alignment-auto-download:true}") boolean forcedAlignmentAutoDownload,
            @Value("${app.shadowing.media.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.shadowing.ffmpeg-path:ffmpeg}") String ffmpegPath,
            @Value("${app.shadowing.media.js-runtimes:deno}") String ytDlpJsRuntimes,
            @Value("${app.shadowing.media.remote-components:ejs:github}") String ytDlpRemoteComponents,
            @Value("${app.shadowing.media.cookies-file:}") String defaultCookiesFile,
            @Value("${app.shadowing.media.cookies-from-browser:}") String defaultCookiesFromBrowser,
            @Value("${app.shadowing.media.proxy:}") String defaultProxy,
            @Value("${app.shadowing.media.pot-provider-url:}") String defaultPotProviderUrl,
            @Value("${app.shadowing.media.player-clients:}") String defaultPlayerClients,
            @Value("${app.shadowing.media.force-ipv4:true}") boolean defaultForceIpv4,
            @Value("${app.shadowing.media.sleep-requests:1}") double defaultSleepRequests) {
        this.repository = repository;
        this.audits = audits;
        this.defaultAzureRegion = trimOrEmpty(defaultAzureRegion).isEmpty() ? "southeastasia" : defaultAzureRegion.trim().toLowerCase(Locale.ROOT);
        this.defaultAzureSpeechKey = trimOrEmpty(defaultAzureSpeechKey);
        this.defaultSttBaseUrl = normalizeDefaultBaseUrl(defaultSttUrl);
        this.defaultSttApiKey = trimOrEmpty(defaultSttApiKey);
        this.defaultSttModel = trimOrEmpty(defaultSttModel).isEmpty() ? "whisper-large-v3-turbo" : defaultSttModel.trim();
        this.defaultForcedAlignmentEnabled = defaultForcedAlignmentEnabled;
        this.forcedAlignmentModelPath = Paths.get(forcedAlignmentModelPath).toAbsolutePath().normalize();
        this.forcedAlignmentAutoDownload = forcedAlignmentAutoDownload;
        this.ytDlpPath = trimOrEmpty(ytDlpPath).isEmpty() ? "yt-dlp" : ytDlpPath.trim();
        this.ffmpegPath = trimOrEmpty(ffmpegPath).isEmpty() ? "ffmpeg" : ffmpegPath.trim();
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

    public ShadowingRuntimeSettingsEntity current() {
        try {
            return repository.findById(1).orElseGet(ShadowingRuntimeSettingsEntity::new);
        } catch (Exception e) {
            log.debug("Không đọc được bảng shadowing_runtime_settings ({}), dùng cấu hình mặc định", e.getMessage());
            return new ShadowingRuntimeSettingsEntity();
        }
    }

    // ===== Azure Pronunciation Assessment =====

    public String azureRegion() {
        var selected=registry==null?null:registry.resolve("shadowing.pronunciation");
        if(selected!=null) return selected.region();
        String dbVal = current().getAzureRegion();
        return notBlank(dbVal) ? dbVal.strip() : defaultAzureRegion;
    }

    public String azureSpeechKey() {
        var selected=registry==null?null:registry.resolve("shadowing.pronunciation");
        if(selected!=null) return selected.apiKey();
        String dbVal = current().getAzureSpeechKey();
        return notBlank(dbVal) ? dbVal.strip() : defaultAzureSpeechKey;
    }

    public boolean azureConfigured() {
        return !azureRegion().isBlank() && !azureSpeechKey().isBlank();
    }

    public boolean azureHasDbOverride() {
        ShadowingRuntimeSettingsEntity row = current();
        return notBlank(row.getAzureRegion()) || notBlank(row.getAzureSpeechKey());
    }

    public String azureKeySource() {
        if(registry!=null && registry.resolve("shadowing.pronunciation")!=null) return "SHARED";
        if (notBlank(current().getAzureSpeechKey())) return "DB";
        if (!defaultAzureSpeechKey.isBlank()) return "CONFIG";
        return "NONE";
    }

    public AzureCandidate resolveAzureCandidate(String rawRegionOrUrl, String rawKey) {
        String region = notBlank(rawRegionOrUrl) ? parseAzureRegion(rawRegionOrUrl) : azureRegion();
        String key = notBlank(rawKey) ? rawKey.strip() : azureSpeechKey();
        return new AzureCandidate(region, key);
    }

    // ===== Whisper STT =====

    public String sttBaseUrl() {
        var selected=registry==null?null:registry.resolve("shadowing.stt");
        if(selected!=null) return selected.baseUrl();
        String dbVal = current().getSttBaseUrl();
        return notBlank(dbVal) ? dbVal.strip() : defaultSttBaseUrl;
    }

    public String sttTranscriptionsUrl() {
        return sttBaseUrl() + "/audio/transcriptions";
    }

    public String sttModel() {
        var selected=registry==null?null:registry.resolve("shadowing.stt");
        if(selected!=null) return selected.model();
        String dbVal = current().getSttModel();
        return notBlank(dbVal) ? dbVal.strip() : defaultSttModel;
    }

    public String sttApiKey() {
        var selected=registry==null?null:registry.resolve("shadowing.stt");
        if(selected!=null) return selected.apiKey();
        String dbVal = current().getSttApiKey();
        return notBlank(dbVal) ? dbVal.strip() : defaultSttApiKey;
    }

    public boolean sttConfigured() {
        boolean keyOk = !sttApiKey().isBlank() || OpenAiSttProber.isLocalBaseUrl(sttBaseUrl());
        return !sttBaseUrl().isBlank() && !sttModel().isBlank() && keyOk;
    }

    public boolean sttHasDbOverride() {
        ShadowingRuntimeSettingsEntity row = current();
        return notBlank(row.getSttBaseUrl()) || notBlank(row.getSttModel()) || notBlank(row.getSttApiKey());
    }

    public String sttKeySource() {
        if(sharedSttSelected()) return "SHARED";
        if (notBlank(current().getSttApiKey())) return "DB";
        if (!defaultSttApiKey.isBlank()) return "CONFIG";
        return "NONE";
    }

    public SttCandidate resolveSttCandidate(String baseUrl, String apiKey, String model) {
        com.example.tnenglish.common.ai.ProviderCredentialGuard.requireExplicitKey(baseUrl, sttBaseUrl(), apiKey);
        String resolvedUrl = notBlank(baseUrl) ? baseUrl.strip() : sttBaseUrl();
        String resolvedKey = notBlank(apiKey) ? apiKey.strip() : sttApiKey();
        String resolvedModel = notBlank(model) ? model.strip() : sttModel();
        return new SttCandidate(resolvedUrl, resolvedKey, resolvedModel);
    }

    // ===== Alignment & yt-dlp =====

    public boolean forcedAlignmentEnabled() {
        Boolean override = current().getForcedAlignmentEnabled();
        return override != null ? override : defaultForcedAlignmentEnabled;
    }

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

    public boolean ytdlpForceIpv4() {
        Boolean override = current().getYtdlpForceIpv4();
        return override != null ? override : defaultForceIpv4;
    }

    public boolean ytdlpHasDbOverride() {
        ShadowingRuntimeSettingsEntity row = current();
        return row.getYtdlpCookiesFile() != null
                || row.getYtdlpCookiesFromBrowser() != null
                || row.getYtdlpProxy() != null
                || row.getYtdlpPotProviderUrl() != null
                || row.getYtdlpForceIpv4() != null;
    }

    public String ytDlpPath() { return ytDlpPath; }
    public String ytDlpJsRuntimes() { return ytDlpJsRuntimes; }

    /** Dựng MediaPipelineConfig động cho mỗi lần import bài Shadowing. */
    public MediaPipelineConfig mediaPipelineConfig() {
        return new MediaPipelineConfig(
                ytDlpPath,
                ffmpegPath,
                ytDlpJsRuntimes,
                ytDlpRemoteComponents,
                ytdlpCookiesFile(),
                ytdlpCookiesFromBrowser(),
                ytdlpProxy(),
                ytdlpPotProviderUrl(),
                defaultPlayerClients,
                ytdlpForceIpv4(),
                defaultSleepRequests,
                sttTranscriptionsUrl(),
                sttApiKey(),
                sttModel(),
                forcedAlignmentEnabled(),
                forcedAlignmentModelPath,
                forcedAlignmentAutoDownload);
    }

    @Transactional("shadowingTransactions")
    public Map<String, Object> update(String actor, Patch patch) {
        if (patch != null && sharedSttSelected() && (patch.sttBaseUrl()!=null || patch.sttModel()!=null || patch.sttApiKey()!=null
                || Boolean.TRUE.equals(patch.resetSttProvider()) || Boolean.TRUE.equals(patch.clearSttApiKey())))
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,"AI_STT_MANAGED_CENTRALLY");
        if (patch == null) {
            throw bad("Thiếu dữ liệu cấu hình.");
        }
        ShadowingRuntimeSettingsEntity entity = repository.findById(1).orElseGet(() -> {
            ShadowingRuntimeSettingsEntity created = new ShadowingRuntimeSettingsEntity();
            created.setId(1);
            return created;
        });
        if (patch.expectedRevision() == null || patch.expectedRevision() != entity.getRowVersion()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                    "Cấu hình đã được cập nhật trước đó. Vui lòng tải lại trang rồi thử lại.");
        }

        if(registry!=null && registry.resolve("shadowing.pronunciation")!=null && (patch.azureRegion()!=null||patch.azureSpeechKey()!=null
                ||Boolean.TRUE.equals(patch.resetAzure())||Boolean.TRUE.equals(patch.clearAzureKey())))
            throw new ResponseStatusException(HttpStatus.CONFLICT,"AI_AZURE_MANAGED_CENTRALLY");
        boolean azureKeyChanged = false;
        if (Boolean.TRUE.equals(patch.resetAzure())) {
            entity.setAzureRegion(null);
            entity.setAzureSpeechKey(null);
            azureKeyChanged = true;
        } else {
            if (patch.azureRegion() != null) {
                String trimmed = patch.azureRegion().strip();
                entity.setAzureRegion(trimmed.isEmpty() ? null : parseAzureRegion(trimmed));
            }
            if (Boolean.TRUE.equals(patch.clearAzureKey())) {
                entity.setAzureSpeechKey(null);
                azureKeyChanged = true;
            } else if (patch.azureSpeechKey() != null && !patch.azureSpeechKey().isBlank()) {
                String trimmed = patch.azureSpeechKey().strip();
                if (trimmed.length() > 500 || trimmed.chars().anyMatch(Character::isISOControl)) {
                    throw bad("API Key Azure không hợp lệ.");
                }
                entity.setAzureSpeechKey(trimmed);
                azureKeyChanged = true;
            }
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
                        entity.setSttBaseUrl(OpenAiSttProber.normalizeAndValidateBaseUrl(trimmed));
                    } catch (IllegalArgumentException ex) {
                        throw bad(ex.getMessage());
                    }
                }
            }
            if (patch.sttModel() != null) {
                String trimmed = patch.sttModel().strip();
                if (trimmed.length() > 120 || trimmed.chars().anyMatch(Character::isISOControl)) {
                    throw bad("Tên model không hợp lệ.");
                }
                entity.setSttModel(trimmed.isEmpty() ? null : trimmed);
            }
            if (Boolean.TRUE.equals(patch.clearSttApiKey())) {
                entity.setSttApiKey(null);
                sttKeyChanged = true;
            } else if (patch.sttApiKey() != null && !patch.sttApiKey().isBlank()) {
                String trimmed = patch.sttApiKey().strip();
                if (trimmed.length() > 500 || trimmed.chars().anyMatch(Character::isISOControl)) {
                    throw bad("API Key không hợp lệ.");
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
            entity.setYtdlpForceIpv4(null);
        } else {
            applyYtDlpPatch(entity, patch);
        }

        entity.setUpdatedBy(actor);
        entity.setUpdatedAt(Instant.now());
        repository.saveAndFlush(entity);

        ShadowingSettingsAuditEntity audit = new ShadowingSettingsAuditEntity();
        audit.setId(UUID.randomUUID());
        audit.setActorId(actor == null || actor.isBlank() ? "admin" : actor);
        audit.setAction("SETTINGS_UPDATE");
        audit.setDetail("azureRegion=" + azureRegion() + ",azureKeyChanged=" + azureKeyChanged
                + ",sttHost=" + OpenAiSttProber.hostOf(sttBaseUrl()) + ",sttModel=" + sttModel()
                + ",sttKeyChanged=" + sttKeyChanged + ",align=" + forcedAlignmentEnabled());
        audit.setCreatedAt(entity.getUpdatedAt());
        audits.save(audit);

        return view();
    }

    private void applyYtDlpPatch(ShadowingRuntimeSettingsEntity entity, Patch patch) {
        if (patch.ytdlpCookiesFromBrowser() != null) {
            String browser = patch.ytdlpCookiesFromBrowser().strip().toLowerCase(Locale.ROOT);
            if (!browser.isEmpty() && !ALLOWED_BROWSERS.contains(browser)) {
                throw bad("Trình duyệt không được hỗ trợ.");
            }
            entity.setYtdlpCookiesFromBrowser(browser);
        }
        if (patch.ytdlpCookiesFile() != null) {
            String raw = patch.ytdlpCookiesFile().strip();
            if (!raw.isEmpty()) {
                if (raw.length() > 500 || raw.startsWith("-") || raw.contains("..")
                        || raw.chars().anyMatch(Character::isISOControl)) {
                    throw bad("Đường dẫn file cookies không hợp lệ.");
                }
                Path path = Paths.get(raw).toAbsolutePath().normalize();
                if (!Files.isRegularFile(path) || !Files.isReadable(path)) {
                    throw bad("Không tìm thấy hoặc không đọc được file cookies tại: " + path);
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
                        "Địa chỉ máy chủ hỗ trợ xác thực phải bắt đầu bằng http:// hoặc https://.");
            }
            entity.setYtdlpPotProviderUrl(raw);
        }
        if (patch.ytdlpForceIpv4() != null) {
            entity.setYtdlpForceIpv4(patch.ytdlpForceIpv4());
        }
    }

    public Map<String, Object> view() {
        ShadowingRuntimeSettingsEntity row = current();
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
        body.put("azureRegion", azureRegion());
        body.put("azureConfigured", azureConfigured());
        body.put("azureHasDbOverride", azureHasDbOverride());
        body.put("azureApiKeyConfigured", !azureSpeechKey().isBlank());
        body.put("azureKeySource", azureKeySource());
        // Safe version metadata only; getters above already resolved this consumer's startup pin.
        body.put("azureConnectionId", registry == null || registry.pinnedConnectionId("shadowing.pronunciation") == null
                ? "" : registry.pinnedConnectionId("shadowing.pronunciation"));

        body.put("sttBaseUrl", sttBaseUrl());
        body.put("sttModel", sttModel());
        body.put("sttConfigured", sttConfigured());
        body.put("sttHasDbOverride", sttHasDbOverride());
        body.put("sttApiKeyConfigured", !sttApiKey().isBlank());
        body.put("sttApiKeySource", sttKeySource());
        // Safe version metadata only; getters above already resolved this consumer's startup pin.
        body.put("sttConnectionId", registry == null || registry.pinnedConnectionId("shadowing.stt") == null
                ? "" : registry.pinnedConnectionId("shadowing.stt"));
        body.put("sttLocalEndpoint", OpenAiSttProber.isLocalBaseUrl(sttBaseUrl()));
        body.put("secretsVisible", false);

        body.put("forcedAlignmentEnabled", forcedAlignmentEnabled());
        body.put("forcedAlignmentModelPresent", modelPresent);
        body.put("forcedAlignmentModelSizeMb", modelSizeMb);

        body.put("ytdlpCookiesFile", ytdlpCookiesFile());
        body.put("ytdlpCookiesFromBrowser", ytdlpCookiesFromBrowser());
        body.put("ytdlpProxy", ytdlpProxy());
        body.put("ytdlpPotProviderUrl", ytdlpPotProviderUrl());
        body.put("ytdlpForceIpv4", ytdlpForceIpv4());
        body.put("ytdlpHasDbOverride", ytdlpHasDbOverride());
        body.put("supportedBrowsers", List.of("chrome", "edge", "firefox", "brave", "chromium", "opera", "vivaldi", "safari"));

        body.put("updatedBy", row.getUpdatedBy());
        body.put("updatedAt", row.getUpdatedAt() == null ? null : row.getUpdatedAt().toString());
        body.put("revision", row.getRowVersion());
        return body;
    }

    /** Chấp nhận cả tên vùng (vd koreacentral) hoặc link endpoint Azure Speech (https://koreacentral.api.cognitive.microsoft.com/). */
    public static String parseAzureRegion(String raw) {
        String trimmed = trimOrEmpty(raw).toLowerCase(Locale.ROOT);
        if (trimmed.isEmpty()) {
            throw bad("Vui lòng nhập vùng máy chủ Azure (ví dụ: koreacentral, southeastasia).");
        }
        if (trimmed.startsWith("http://") || trimmed.startsWith("https://")) {
            try {
                URI uri = URI.create(trimmed);
                String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
                Matcher m = AZURE_HOST_REGION.matcher(host);
                if (m.matches()) {
                    return m.group(1);
                }
            } catch (IllegalArgumentException ignored) {
                // fall through
            }
            throw bad("Đường dẫn Azure Speech không hợp lệ. Nhập tên vùng (vd: koreacentral) hoặc endpoint *.api.cognitive.microsoft.com.");
        }
        if (!AZURE_REGION_PATTERN.matcher(trimmed).matches()) {
            throw bad("Tên vùng Azure không hợp lệ (chỉ gồm chữ thường và số, vd: koreacentral, southeastasia).");
        }
        return trimmed;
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
            // ignore
        }
        return null;
    }

    private static void validateUriWithSchemes(String raw, int maxLen, Set<String> schemes, String errorMessage) {
        if (raw.length() > maxLen || raw.startsWith("-") || raw.chars().anyMatch(Character::isISOControl)) {
            throw bad(errorMessage);
        }
        try {
            URI uri = URI.create(raw);
            String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
            if (!schemes.contains(scheme) || uri.getHost() == null || uri.getHost().isBlank()) {
                throw bad(errorMessage);
            }
        } catch (IllegalArgumentException ex) {
            throw bad(errorMessage);
        }
    }

    private static String normalizeDefaultBaseUrl(String raw) {
        String trimmed = trimOrEmpty(raw);
        if (trimmed.isEmpty()) return "https://api.groq.com/openai/v1";
        if (trimmed.endsWith("/audio/transcriptions")) {
            trimmed = trimmed.substring(0, trimmed.length() - "/audio/transcriptions".length());
        }
        while (trimmed.endsWith("/")) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        return trimmed;
    }

    private static ResponseStatusException bad(String message) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, message);
    }

    private static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }

    private static String trimOrEmpty(String value) {
        return value == null ? "" : value.trim();
    }

    public record AzureCandidate(String region, String apiKey) {}
    public record SttCandidate(String baseUrl, String apiKey, String model) {}

    public record Patch(
            String azureRegion,
            String azureSpeechKey,
            Boolean clearAzureKey,
            Boolean resetAzure,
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
            Boolean ytdlpForceIpv4,
            Boolean resetYtDlp,
            Integer expectedRevision
    ) {}
}
