package com.example.tnenglish.speakingservice.operations;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import java.time.Instant;

@Entity
@Table(name = "speaking_runtime_settings")
public class RuntimeSettingsEntity {
    @Id
    private Integer id = 1;
    @Column(name = "catalog_enabled")
    private Boolean catalogEnabled;
    @Column(name = "new_sessions_enabled")
    private Boolean newSessionsEnabled;
    @Column(name = "realtime_enabled")
    private Boolean realtimeEnabled;
    @Column(name = "webrtc_enabled")
    private Boolean webrtcEnabled;
    @Column(name = "turn_based_enabled")
    private Boolean turnBasedEnabled;
    @Column(name = "reports_enabled")
    private Boolean reportsEnabled;
    @Column(name = "topic_speaking_enabled", nullable = false)
    private boolean topicSpeakingEnabled;
    @Column(name = "free_talk_enabled", nullable = false)
    private boolean freeTalkEnabled;
    @Column(name = "numeric_rubric_enabled", nullable = false)
    private boolean numericRubricEnabled;
    @Column(name = "live_objective_eval_enabled", nullable = false)
    private boolean liveObjectiveEvalEnabled = true;
    @Column(name = "daily_quota_seconds")
    private Integer dailyQuotaSeconds;
    @Column(name = "retention_days")
    private Integer retentionDays;
    @Column(name = "default_voice", length = 40)
    private String defaultVoice;
    @Column(name = "text_base_url", length = 300)
    private String textBaseUrl;
    @Column(name = "text_model", length = 120)
    private String textModel;
    @Column(name = "text_api_key", length = 500)
    private String textApiKey;
    @Column(name = "realtime_base_url", length = 300)
    private String realtimeBaseUrl;
    @Column(name = "realtime_model", length = 120)
    private String realtimeModel;
    @Column(name = "realtime_api_key", length = 500)
    private String realtimeApiKey;
    @Column(name = "updated_by", length = 64)
    private String updatedBy;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();
    @Version
    @Column(name = "row_version", nullable = false)
    private int rowVersion;

    public Integer getId() { return id; }
    public Boolean getCatalogEnabled() { return catalogEnabled; }
    public Boolean getNewSessionsEnabled() { return newSessionsEnabled; }
    public Boolean getRealtimeEnabled() { return realtimeEnabled; }
    public Boolean getWebrtcEnabled() { return webrtcEnabled; }
    public Boolean getTurnBasedEnabled() { return turnBasedEnabled; }
    public Boolean getReportsEnabled() { return reportsEnabled; }
    public boolean isTopicSpeakingEnabled() { return topicSpeakingEnabled; }
    public boolean isFreeTalkEnabled() { return freeTalkEnabled; }
    public boolean isNumericRubricEnabled() { return numericRubricEnabled; }
    public boolean isLiveObjectiveEvalEnabled() { return liveObjectiveEvalEnabled; }
    public Integer getDailyQuotaSeconds() { return dailyQuotaSeconds; }
    public Integer getRetentionDays() { return retentionDays; }
    public String getDefaultVoice() { return defaultVoice; }
    public String getTextBaseUrl() { return textBaseUrl; }
    public String getTextModel() { return textModel; }
    public String getTextApiKey() { return textApiKey; }
    public String getRealtimeBaseUrl() { return realtimeBaseUrl; }
    public String getRealtimeModel() { return realtimeModel; }
    public String getRealtimeApiKey() { return realtimeApiKey; }
    public String getUpdatedBy() { return updatedBy; }
    public Instant getUpdatedAt() { return updatedAt; }
    public int getRowVersion() { return rowVersion; }

    public void setId(Integer id) { this.id = id; }
    public void setCatalogEnabled(Boolean value) { this.catalogEnabled = value; }
    public void setNewSessionsEnabled(Boolean value) { this.newSessionsEnabled = value; }
    public void setRealtimeEnabled(Boolean value) { this.realtimeEnabled = value; }
    public void setWebrtcEnabled(Boolean value) { this.webrtcEnabled = value; }
    public void setTurnBasedEnabled(Boolean value) { this.turnBasedEnabled = value; }
    public void setReportsEnabled(Boolean value) { this.reportsEnabled = value; }
    public void setTopicSpeakingEnabled(boolean value) { this.topicSpeakingEnabled = value; }
    public void setFreeTalkEnabled(boolean value) { this.freeTalkEnabled = value; }
    public void setNumericRubricEnabled(boolean value) { this.numericRubricEnabled = value; }
    public void setLiveObjectiveEvalEnabled(boolean value) { this.liveObjectiveEvalEnabled = value; }
    public void setDailyQuotaSeconds(Integer value) { this.dailyQuotaSeconds = value; }
    public void setRetentionDays(Integer value) { this.retentionDays = value; }
    public void setDefaultVoice(String value) { this.defaultVoice = value; }
    public void setTextBaseUrl(String value) { this.textBaseUrl = value; }
    public void setTextModel(String value) { this.textModel = value; }
    public void setTextApiKey(String value) { this.textApiKey = value; }
    public void setRealtimeBaseUrl(String value) { this.realtimeBaseUrl = value; }
    public void setRealtimeModel(String value) { this.realtimeModel = value; }
    public void setRealtimeApiKey(String value) { this.realtimeApiKey = value; }
    public void setUpdatedBy(String value) { this.updatedBy = value; }
    public void setUpdatedAt(Instant value) { this.updatedAt = value; }
}
