package com.example.tnenglish.literacy.config;

import com.example.tnenglish.aicore.llm.LlmConfig;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/** Giữ nghiệp vụ Reading; chỉ chọn registry khi triển khai đã bật và Admin gán rõ tác vụ. */
@Component
public class ReadingAiSettings {
    private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
    @org.springframework.beans.factory.annotation.Autowired
    void useRegistry(@org.springframework.beans.factory.annotation.Qualifier("readingRegistry") com.example.tnenglish.common.ai.AiConnectionRegistry registry) { this.registry=registry; }
    private final boolean enabled;
    private final LlmConfig config;
    private final int dailyLimit;
    private final int hourlyLimit;

    public ReadingAiSettings(
            @Value("${app.reading.ai.enabled:false}") boolean enabled,
            @Value("${app.reading.ai.base-url:}") String baseUrl,
            @Value("${app.reading.ai.api-key:}") String apiKey,
            @Value("${app.reading.ai.model:}") String model,
            @Value("${app.reading.ai.daily-limit:30}") int dailyLimit,
            @Value("${app.reading.ai.global-hourly-limit:300}") int hourlyLimit) {
        this.enabled = enabled;
        this.config = new LlmConfig(baseUrl.strip(), apiKey.strip(), model.strip());
        this.dailyLimit = Math.clamp(dailyLimit, 1, 200);
        this.hourlyLimit = Math.clamp(hourlyLimit, 1, 5000);
    }
    public boolean available() { return enabled && config().isConfigured(); }
    public LlmConfig config() { return registry==null?config:registry.select("reading.explanation",()->config,p->new LlmConfig(p.baseUrl(),p.apiKey(),p.model())); }
    public int dailyLimit() { return dailyLimit; }
    public int hourlyLimit() { return hourlyLimit; }
}
