package com.example.tnenglish.speakingservice.operations;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.realtime.WebRtcProperties;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Combines deployment configuration with audited runtime operator overrides (id=1).
 * Secrets never live in the database; toggling a flag cannot bypass missing provider credentials.
 */
@Service
public class RuntimeSettingsService {
    private final RuntimeSettingsRepository repository;
    private final AdminAuditRepository audits;
    private final SpeakingProperties properties;
    private final WebRtcProperties webRtc;

    public RuntimeSettingsService(RuntimeSettingsRepository repository, AdminAuditRepository audits,
                                  SpeakingProperties properties, WebRtcProperties webRtc) {
        this.repository = repository;
        this.audits = audits;
        this.properties = properties;
        this.webRtc = webRtc;
    }

    public RuntimeSettingsEntity current() {
        return repository.findById(1).orElseGet(RuntimeSettingsEntity::new);
    }

    public boolean catalogEnabled() {
        Boolean override = current().getCatalogEnabled();
        return override != null ? override : properties.catalogEnabled();
    }

    public boolean newSessionsEnabled() {
        Boolean override = current().getNewSessionsEnabled();
        return override != null ? override : properties.newSessionsEnabled();
    }

    public boolean realtimeEnabled() {
        Boolean override = current().getRealtimeEnabled();
        return override != null ? override : properties.realtimeEnabled();
    }

    public boolean webrtcEnabled() {
        Boolean override = current().getWebrtcEnabled();
        return override != null ? override : webRtc.enabled();
    }

    public boolean turnBasedEnabled() {
        Boolean override = current().getTurnBasedEnabled();
        return override != null ? override : properties.turnBasedEnabled();
    }

    public boolean reportsEnabled() {
        Boolean override = current().getReportsEnabled();
        return override != null ? override : properties.reportsEnabled();
    }

    public boolean topicSpeakingEnabled() { return current().isTopicSpeakingEnabled(); }
    public boolean freeTalkEnabled() { return current().isFreeTalkEnabled(); }
    public boolean numericRubricEnabled() { return current().isNumericRubricEnabled(); }
    public boolean liveObjectiveEvalEnabled() { return current().isLiveObjectiveEvalEnabled(); }

    public int dailyQuotaSeconds() {
        Integer override = current().getDailyQuotaSeconds();
        return override != null ? override : properties.dailyQuotaSeconds();
    }

    public int retentionDays() {
        Integer override = current().getRetentionDays();
        return override != null ? override : properties.retentionDays();
    }

    public String defaultVoice() {
        String override = current().getDefaultVoice();
        List<String> voices = properties.voices();
        if (override != null && voices.contains(override)) return override;
        return voices.isEmpty() ? "Aoede" : voices.getFirst();
    }

    public String resolveVoice(String requested) {
        if (requested == null || requested.isBlank()) return defaultVoice();
        String trimmed = requested.strip();
        if (!properties.voices().contains(trimmed)) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        return trimmed;
    }

    public boolean webrtcReady() {
        return realtimeEnabled() && webrtcEnabled() && webRtc.credentialsConfigured() && realtimeCredentialsConfigured();
    }

    public boolean geminiDirectReady() {
        return realtimeEnabled() && !webrtcEnabled() && realtimeCredentialsConfigured();
    }

    public boolean realtimeReady() {
        return webrtcReady() || geminiDirectReady();
    }

    public String textBaseUrl() {
        String dbVal = current().getTextBaseUrl();
        if (dbVal != null && !dbVal.isBlank()) return dbVal.strip();
        return properties.textBaseUrl() == null ? "" : properties.textBaseUrl().strip();
    }

    public String textModel() {
        String dbVal = current().getTextModel();
        if (dbVal != null && !dbVal.isBlank()) return dbVal.strip();
        return properties.textModel() == null ? "" : properties.textModel().strip();
    }

    public String textApiKey() {
        String dbVal = current().getTextApiKey();
        if (dbVal != null && !dbVal.isBlank()) return dbVal.strip();
        return properties.textApiKey() == null ? "" : properties.textApiKey().strip();
    }

    public String textKeySource() {
        String dbVal = current().getTextApiKey();
        if (dbVal != null && !dbVal.isBlank()) return "DB";
        if (properties.textApiKey() != null && !properties.textApiKey().isBlank()) return "CONFIG";
        return "NONE";
    }

    public boolean textHasDbOverride() {
        RuntimeSettingsEntity row = current();
        return notBlank(row.getTextBaseUrl()) || notBlank(row.getTextModel()) || notBlank(row.getTextApiKey());
    }

    public String textProviderSource() {
        if (!textConfigured()) return "NONE";
        return textHasDbOverride() ? "DB" : "CONFIG";
    }

    public boolean textConfigured() {
        return !textBaseUrl().isBlank() && !textApiKey().isBlank() && !textModel().isBlank();
    }

    public String realtimeBaseUrl() {
        String dbVal = current().getRealtimeBaseUrl();
        if (notBlank(dbVal)) return dbVal.strip();
        return notBlank(properties.geminiEndpoint()) ? properties.geminiEndpoint().strip() : "https://generativelanguage.googleapis.com";
    }

    public String realtimeModel() {
        String dbVal = current().getRealtimeModel();
        if (notBlank(dbVal)) return dbVal.strip();
        if (webrtcEnabled() && notBlank(webRtc.model())) return webRtc.model().strip();
        return properties.geminiModel() == null ? "" : properties.geminiModel().strip();
    }

    public String realtimeApiKey() {
        String dbVal = current().getRealtimeApiKey();
        if (notBlank(dbVal)) return dbVal.strip();
        return properties.geminiApiKey() == null ? "" : properties.geminiApiKey().strip();
    }

    public String realtimeKeySource() {
        if (notBlank(current().getRealtimeApiKey())) return "DB";
        if (notBlank(properties.geminiApiKey())) return "CONFIG";
        return "NONE";
    }

    public boolean realtimeHasDbOverride() {
        RuntimeSettingsEntity row = current();
        return notBlank(row.getRealtimeBaseUrl()) || notBlank(row.getRealtimeModel()) || notBlank(row.getRealtimeApiKey());
    }

    public boolean realtimeCredentialsConfigured() {
        return !realtimeBaseUrl().isBlank() && !realtimeApiKey().isBlank() && !realtimeModel().isBlank();
    }

    public String realtimeProviderSource() {
        if (!realtimeCredentialsConfigured()) return "NONE";
        return realtimeHasDbOverride() ? "DB" : "CONFIG";
    }

    public TextProviderConfig resolveTextProvider(String overrideBaseUrl, String overrideApiKey, String overrideModel) {
        String baseUrl = notBlank(overrideBaseUrl) ? overrideBaseUrl.strip() : textBaseUrl();
        String apiKey = notBlank(overrideApiKey) ? overrideApiKey.strip() : textApiKey();
        String model = notBlank(overrideModel) ? overrideModel.strip() : textModel();
        return new TextProviderConfig(baseUrl, apiKey, model);
    }

    public TextProviderConfig resolveRealtimeProvider(String overrideBaseUrl, String overrideApiKey, String overrideModel) {
        String baseUrl = notBlank(overrideBaseUrl) ? overrideBaseUrl.strip() : realtimeBaseUrl();
        String apiKey = notBlank(overrideApiKey) ? overrideApiKey.strip() : realtimeApiKey();
        String model = notBlank(overrideModel) ? overrideModel.strip() : realtimeModel();
        return new TextProviderConfig(baseUrl, apiKey, model);
    }

    public boolean reportTextReady() {
        return reportsEnabled() && textConfigured();
    }

    @Transactional
    public Map<String, Object> update(String actor, Patch patch, List<String> grantedPermissions) {
        if (patch == null) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        RuntimeSettingsEntity entity = repository.findById(1).orElseGet(() -> {
            RuntimeSettingsEntity created = new RuntimeSettingsEntity();
            created.setId(1);
            return created;
        });
        if (patch.expectedRevision() == null || patch.expectedRevision() != entity.getRowVersion()) {
            throw new AppException(SpeakingErrorCode.REVISION_CONFLICT);
        }
        if (patch.dailyQuotaSeconds() != null && (patch.dailyQuotaSeconds() < 60 || patch.dailyQuotaSeconds() > 14_400)) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        if (patch.retentionDays() != null && (patch.retentionDays() < 1 || patch.retentionDays() > 365)) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        if (patch.defaultVoice() != null && !patch.defaultVoice().isBlank()
                && !properties.voices().contains(patch.defaultVoice().strip())) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        if (patch.catalogEnabled() != null) entity.setCatalogEnabled(patch.catalogEnabled());
        if (patch.newSessionsEnabled() != null) entity.setNewSessionsEnabled(patch.newSessionsEnabled());
        if (patch.realtimeEnabled() != null) entity.setRealtimeEnabled(patch.realtimeEnabled());
        if (patch.webrtcEnabled() != null) entity.setWebrtcEnabled(patch.webrtcEnabled());
        if (patch.turnBasedEnabled() != null) entity.setTurnBasedEnabled(patch.turnBasedEnabled());
        if (patch.reportsEnabled() != null) entity.setReportsEnabled(patch.reportsEnabled());
        if (patch.topicSpeakingEnabled() != null) entity.setTopicSpeakingEnabled(patch.topicSpeakingEnabled());
        if (patch.freeTalkEnabled() != null) entity.setFreeTalkEnabled(patch.freeTalkEnabled());
        if (patch.numericRubricEnabled() != null) entity.setNumericRubricEnabled(patch.numericRubricEnabled());
        if (patch.liveObjectiveEvalEnabled() != null) entity.setLiveObjectiveEvalEnabled(patch.liveObjectiveEvalEnabled());
        if (patch.dailyQuotaSeconds() != null) entity.setDailyQuotaSeconds(patch.dailyQuotaSeconds());
        if (patch.retentionDays() != null) entity.setRetentionDays(patch.retentionDays());
        if (patch.defaultVoice() != null) {
            entity.setDefaultVoice(patch.defaultVoice().isBlank() ? null : patch.defaultVoice().strip());
        }
        boolean textKeyChanged = false;
        if (Boolean.TRUE.equals(patch.resetTextProvider())) {
            entity.setTextBaseUrl(null);
            entity.setTextModel(null);
            entity.setTextApiKey(null);
            textKeyChanged = true;
        } else {
            if (patch.textBaseUrl() != null) {
                String trimmed = patch.textBaseUrl().strip();
                if (trimmed.isEmpty()) {
                    entity.setTextBaseUrl(null);
                } else {
                    validateProviderBaseUrl(trimmed);
                    entity.setTextBaseUrl(trimmed);
                }
            }
            if (patch.textModel() != null) {
                String trimmed = patch.textModel().strip();
                if (trimmed.length() > 120) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
                entity.setTextModel(trimmed.isEmpty() ? null : trimmed);
            }
            if (Boolean.TRUE.equals(patch.clearTextApiKey())) {
                entity.setTextApiKey(null);
                textKeyChanged = true;
            } else if (patch.textApiKey() != null && !patch.textApiKey().isBlank()) {
                String trimmed = patch.textApiKey().strip();
                if (trimmed.length() > 500) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
                entity.setTextApiKey(trimmed);
                textKeyChanged = true;
            }
        }
        boolean realtimeKeyChanged = false;
        if (Boolean.TRUE.equals(patch.resetRealtimeProvider())) {
            entity.setRealtimeBaseUrl(null);
            entity.setRealtimeModel(null);
            entity.setRealtimeApiKey(null);
            realtimeKeyChanged = true;
        } else {
            if (patch.realtimeBaseUrl() != null) {
                String trimmed = patch.realtimeBaseUrl().strip();
                if (trimmed.isEmpty()) {
                    entity.setRealtimeBaseUrl(null);
                } else {
                    validateProviderBaseUrl(trimmed);
                    entity.setRealtimeBaseUrl(trimmed);
                }
            }
            if (patch.realtimeModel() != null) {
                String trimmed = patch.realtimeModel().strip();
                if (trimmed.length() > 120) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
                entity.setRealtimeModel(trimmed.isEmpty() ? null : trimmed);
            }
            if (patch.realtimeApiKey() != null && !patch.realtimeApiKey().isBlank()) {
                String trimmed = patch.realtimeApiKey().strip();
                if (trimmed.length() > 500) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
                entity.setRealtimeApiKey(trimmed);
                realtimeKeyChanged = true;
            }
        }
        entity.setUpdatedBy(actor);
        entity.setUpdatedAt(Instant.now());
        repository.saveAndFlush(entity);

        AdminAuditEntity audit = new AdminAuditEntity();
        audit.setId(UUID.randomUUID());
        audit.setActorId(actor);
        audit.setAction("SETTINGS_UPDATE");
        audit.setTargetId("speaking_runtime_settings:1");
        audit.setDetail("quota=" + dailyQuotaSeconds() + ",retention=" + retentionDays()
                + ",topic=" + entity.isTopicSpeakingEnabled() + ",freeTalk=" + entity.isFreeTalkEnabled()
                + ",numericRubric=" + entity.isNumericRubricEnabled()
                + ",textHost=" + hostOf(textBaseUrl()) + ",textModel=" + textModel()
                + ",textKeyChanged=" + textKeyChanged
                + ",rtHost=" + hostOf(realtimeBaseUrl()) + ",rtModel=" + realtimeModel()
                + ",rtKeyChanged=" + realtimeKeyChanged);
        audit.setCreatedAt(entity.getUpdatedAt());
        audits.save(audit);
        return view(grantedPermissions, true);
    }

    public Map<String, Object> view(List<String> grantedPermissions, boolean canManage) {
        RuntimeSettingsEntity row = current();
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("catalogEnabled", catalogEnabled());
        body.put("newSessionsEnabled", newSessionsEnabled());
        body.put("realtimeEnabled", realtimeEnabled());
        body.put("realtimeConfigured", realtimeReady());
        body.put("realtimeTransport", webrtcEnabled() ? "WEBRTC_AGENT" : "PROVIDER_WSS");
        body.put("webrtcEnabled", webrtcEnabled());
        body.put("webrtcConfigured", webrtcReady());
        body.put("turnBasedEnabled", turnBasedEnabled());
        body.put("realtimeBaseUrl", realtimeBaseUrl());
        body.put("realtimeModel", realtimeModel());
        body.put("realtimeProviderHost", realtimeCredentialsConfigured() ? hostOf(realtimeBaseUrl()) : "");
        body.put("realtimeActiveModel", realtimeCredentialsConfigured() ? realtimeModel() : "");
        body.put("realtimeProviderSource", realtimeProviderSource());
        body.put("realtimeHasDbOverride", realtimeHasDbOverride());
        body.put("realtimeDefaultConfigured", properties.geminiCredentialsConfigured()
                || (webRtc.credentialsConfigured() && notBlank(properties.geminiApiKey())));
        body.put("realtimeApiKeyConfigured", !realtimeApiKey().isBlank());
        body.put("realtimeApiKeySource", realtimeKeySource());
        body.put("turnBasedConfigured", textConfigured());
        body.put("textBaseUrl", textBaseUrl());
        body.put("textModel", textModel());
        body.put("textProviderHost", textConfigured() ? hostOf(textBaseUrl()) : "");
        body.put("textActiveModel", textConfigured() ? textModel() : "");
        body.put("textProviderSource", textProviderSource());
        body.put("textHasDbOverride", textHasDbOverride());
        body.put("textDefaultConfigured", properties.textConfigured());
        body.put("textApiKeyConfigured", !textApiKey().isBlank());
        body.put("textApiKeySource", textKeySource());
        body.put("sttConfigured", properties.groqConfigured());
        body.put("ttsConfigured", properties.ttsConfigured());
        body.put("reportsEnabled", reportsEnabled());
        body.put("topicSpeakingEnabled", row.isTopicSpeakingEnabled());
        body.put("freeTalkEnabled", row.isFreeTalkEnabled());
        body.put("numericRubricEnabled", row.isNumericRubricEnabled());
        body.put("liveObjectiveEvalEnabled", row.isLiveObjectiveEvalEnabled());
        body.put("dailyQuotaSeconds", dailyQuotaSeconds());
        body.put("retentionDays", retentionDays());
        body.put("defaultVoice", defaultVoice());
        body.put("voices", properties.voices());
        body.put("policyVersion", properties.policyVersion());
        body.put("promptVersion", properties.promptVersion());
        body.put("rubricVersion", properties.rubricVersion());
        body.put("updatedAt", row.getUpdatedAt() == null ? null : row.getUpdatedAt().toString());
        body.put("revision", row.getRowVersion());
        body.put("configurationEditable", canManage);
        body.put("secretsVisible", false);
        body.put("grantedPermissions", grantedPermissions);
        return body;
    }

    private static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }

    private static String hostOf(String url) {
        if (!notBlank(url)) return "";
        try {
            var uri = java.net.URI.create(url.strip());
            String host = uri.getHost() == null ? "" : uri.getHost();
            return uri.getPort() > 0 ? host + ":" + uri.getPort() : host;
        } catch (Exception ignored) {
            return "";
        }
    }

    private static void validateProviderBaseUrl(String raw) {
        if (raw.length() > 300) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        java.net.URI uri;
        try { uri = java.net.URI.create(raw); }
        catch (IllegalArgumentException ex) { throw new AppException(SpeakingErrorCode.REQUEST_INVALID); }
        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(java.util.Locale.ROOT);
        String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(java.util.Locale.ROOT);
        boolean localHttp = "http".equals(scheme) && ("localhost".equals(host) || "127.0.0.1".equals(host));
        if ((!"https".equals(scheme) && !localHttp) || host.isBlank() || uri.getUserInfo() != null || uri.getQuery() != null) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
    }

    public record TextProviderConfig(String baseUrl, String apiKey, String model) {}

    public record Patch(Boolean catalogEnabled, Boolean newSessionsEnabled, Boolean realtimeEnabled,
                        Boolean webrtcEnabled, Boolean turnBasedEnabled, Boolean reportsEnabled,
                        Boolean topicSpeakingEnabled, Boolean freeTalkEnabled,
                        Boolean numericRubricEnabled, Boolean liveObjectiveEvalEnabled,
                        Integer dailyQuotaSeconds, Integer retentionDays, String defaultVoice,
                        String textBaseUrl, String textModel, String textApiKey, Boolean clearTextApiKey,
                        Boolean resetTextProvider,
                        String realtimeBaseUrl, String realtimeModel, String realtimeApiKey,
                        Boolean resetRealtimeProvider,
                        Integer expectedRevision) {}
}
