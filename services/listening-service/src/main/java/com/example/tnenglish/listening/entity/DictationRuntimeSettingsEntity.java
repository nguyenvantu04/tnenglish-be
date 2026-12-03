package com.example.tnenglish.listening.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import java.time.Instant;

/**
 * Bảng singleton (id = 1) lưu cấu hình ghi đè lúc chạy của dictation-service.
 * Giá trị null nghĩa là kế thừa cấu hình mặc định trong application.yaml / biến môi trường.
 */
@Entity
@Table(name = "dictation_runtime_settings", schema = "dictation")
public class DictationRuntimeSettingsEntity {

    @Id
    private Integer id = 1;

    @Column(name = "stt_base_url", length = 300)
    private String sttBaseUrl;

    @Column(name = "stt_model", length = 120)
    private String sttModel;

    @Column(name = "stt_api_key", length = 500)
    private String sttApiKey;

    @Column(name = "forced_alignment_enabled")
    private Boolean forcedAlignmentEnabled;

    @Column(name = "ytdlp_cookies_file", length = 500)
    private String ytdlpCookiesFile;

    @Column(name = "ytdlp_cookies_from_browser", length = 40)
    private String ytdlpCookiesFromBrowser;

    @Column(name = "ytdlp_proxy", length = 300)
    private String ytdlpProxy;

    @Column(name = "ytdlp_pot_provider_url", length = 300)
    private String ytdlpPotProviderUrl;

    @Column(name = "ytdlp_player_clients", length = 120)
    private String ytdlpPlayerClients;

    @Column(name = "ytdlp_force_ipv4")
    private Boolean ytdlpForceIpv4;

    @Column(name = "ytdlp_sleep_requests")
    private Double ytdlpSleepRequests;

    @Column(name = "updated_by", length = 64)
    private String updatedBy;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    @Version
    @Column(name = "row_version", nullable = false)
    private int rowVersion;

    public Integer getId() { return id; }
    public String getSttBaseUrl() { return sttBaseUrl; }
    public String getSttModel() { return sttModel; }
    public String getSttApiKey() { return sttApiKey; }
    public Boolean getForcedAlignmentEnabled() { return forcedAlignmentEnabled; }
    public String getYtdlpCookiesFile() { return ytdlpCookiesFile; }
    public String getYtdlpCookiesFromBrowser() { return ytdlpCookiesFromBrowser; }
    public String getYtdlpProxy() { return ytdlpProxy; }
    public String getYtdlpPotProviderUrl() { return ytdlpPotProviderUrl; }
    public String getYtdlpPlayerClients() { return ytdlpPlayerClients; }
    public Boolean getYtdlpForceIpv4() { return ytdlpForceIpv4; }
    public Double getYtdlpSleepRequests() { return ytdlpSleepRequests; }
    public String getUpdatedBy() { return updatedBy; }
    public Instant getUpdatedAt() { return updatedAt; }
    public int getRowVersion() { return rowVersion; }

    public void setId(Integer id) { this.id = id; }
    public void setSttBaseUrl(String sttBaseUrl) { this.sttBaseUrl = sttBaseUrl; }
    public void setSttModel(String sttModel) { this.sttModel = sttModel; }
    public void setSttApiKey(String sttApiKey) { this.sttApiKey = sttApiKey; }
    public void setForcedAlignmentEnabled(Boolean forcedAlignmentEnabled) { this.forcedAlignmentEnabled = forcedAlignmentEnabled; }
    public void setYtdlpCookiesFile(String ytdlpCookiesFile) { this.ytdlpCookiesFile = ytdlpCookiesFile; }
    public void setYtdlpCookiesFromBrowser(String ytdlpCookiesFromBrowser) { this.ytdlpCookiesFromBrowser = ytdlpCookiesFromBrowser; }
    public void setYtdlpProxy(String ytdlpProxy) { this.ytdlpProxy = ytdlpProxy; }
    public void setYtdlpPotProviderUrl(String ytdlpPotProviderUrl) { this.ytdlpPotProviderUrl = ytdlpPotProviderUrl; }
    public void setYtdlpPlayerClients(String ytdlpPlayerClients) { this.ytdlpPlayerClients = ytdlpPlayerClients; }
    public void setYtdlpForceIpv4(Boolean ytdlpForceIpv4) { this.ytdlpForceIpv4 = ytdlpForceIpv4; }
    public void setYtdlpSleepRequests(Double ytdlpSleepRequests) { this.ytdlpSleepRequests = ytdlpSleepRequests; }
    public void setUpdatedBy(String updatedBy) { this.updatedBy = updatedBy; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
