package com.example.tnenglish.vocabularyservice.reading.context;

import com.example.tnenglish.aicore.llm.LlmConfig;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/** Cấu hình riêng thuộc Vocabulary; không đọc chéo DB Speaking khi phục vụ request. */
@Component
public class ContextReadingSettings {
    private static final Logger log = LoggerFactory.getLogger(ContextReadingSettings.class);
    private static final Snapshot DISABLED = new Snapshot(false, new LlmConfig("", "", ""));
    private record Snapshot(boolean enabled, LlmConfig llm) {}

    private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
    @org.springframework.beans.factory.annotation.Autowired
    void useRegistry(com.example.tnenglish.common.ai.AiConnectionRegistry registry) { this.registry=registry; }
    private final JdbcTemplate jdbc;
    private final String enabledOverride;
    private final LlmConfig environment;
    private final int dailyLimit;
    private final int globalHourlyLimit;
    private final int retentionDays;
    private volatile Snapshot cached = DISABLED;
    private volatile long refreshAt;
    private boolean warned;

    public ContextReadingSettings(JdbcTemplate jdbc,
            @Value("${app.vocabulary.context-reading.enabled:}") String enabledOverride,
            @Value("${app.vocabulary.context-reading.base-url:}") String baseUrl,
            @Value("${app.vocabulary.context-reading.api-key:}") String apiKey,
            @Value("${app.vocabulary.context-reading.model:}") String model,
            @Value("${app.vocabulary.context-reading.daily-limit:5}") int dailyLimit,
            @Value("${app.vocabulary.context-reading.global-hourly-limit:100}") int globalHourlyLimit,
            @Value("${app.vocabulary.context-reading.retention-days:7}") int retentionDays) {
        this.jdbc = jdbc;
        this.enabledOverride = clean(enabledOverride);
        this.environment = new LlmConfig(clean(baseUrl), clean(apiKey), clean(model));
        this.dailyLimit = dailyLimit;
        this.globalHourlyLimit = globalHourlyLimit;
        this.retentionDays = retentionDays;
    }

    public boolean enabled() {
        if (!enabledOverride.isEmpty()) return Boolean.parseBoolean(enabledOverride);
        return current().enabled();
    }
    public LlmConfig llm() {
        return registry==null?legacyLlm():registry.select("vocabulary.context-reading",this::legacyLlm,p->new LlmConfig(p.baseUrl(),p.apiKey(),p.model()));
    }
    private LlmConfig legacyLlm() {
        // Override phải đủ bộ: không ghép endpoint mới với key/model thuộc provider khác.
        if (!environment.baseUrl().isEmpty() || !environment.apiKey().isEmpty() || !environment.model().isEmpty()) return environment;
        return current().llm();
    }
    public boolean available() { return enabled() && llm().isConfigured(); }
    public int dailyLimit() { return dailyLimit; }
    public int globalHourlyLimit() { return globalHourlyLimit; }
    public int retentionDays() { return retentionDays; }

    private Snapshot current() {
        if (System.nanoTime() < refreshAt) return cached;
        synchronized (this) {
            if (System.nanoTime() < refreshAt) return cached;
            try {
                var rows = jdbc.query("""
                    IF OBJECT_ID(N'dbo.vocabulary_context_reading_settings',N'U') IS NOT NULL
                        SELECT enabled,base_url,api_key,model FROM dbo.vocabulary_context_reading_settings WHERE id=1
                    ELSE SELECT CAST(0 AS bit) AS enabled, N'' AS base_url, N'' AS api_key, N'' AS model
                    """, (rs, n) -> new Snapshot(rs.getBoolean("enabled"), new LlmConfig(
                        clean(rs.getString("base_url")), clean(rs.getString("api_key")), clean(rs.getString("model")))));
                cached = rows.isEmpty() ? DISABLED : rows.getFirst();
                warned = false;
            } catch (DataAccessException ex) {
                // Fail closed, không log exception SQL/connection string có thể chứa dữ liệu nhạy cảm.
                cached = DISABLED;
                if (!warned) log.warn("Context reading runtime settings unavailable; feature disabled");
                warned = true;
            }
            refreshAt = System.nanoTime() + 5_000_000_000L;
            return cached;
        }
    }
    private static String clean(String value) { return value == null ? "" : value.strip(); }
}
