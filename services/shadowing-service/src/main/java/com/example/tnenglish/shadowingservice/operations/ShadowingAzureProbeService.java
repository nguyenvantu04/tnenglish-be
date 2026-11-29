package com.example.tnenglish.shadowingservice.operations;

import com.example.tnenglish.aicore.probe.AzureSpeechProber;
import org.springframework.stereotype.Service;

/** Spring bean kiểm tra kết nối thực tế tới Azure Speech — uỷ quyền cho {@link AzureSpeechProber} trong {@code tnenglish-ai-core}. */
@Service
public class ShadowingAzureProbeService {

    private final AzureSpeechProber prober = new AzureSpeechProber();

    public record AzureProbeResult(
            boolean ok,
            int statusCode,
            long latencyMs,
            String region,
            String message,
            String errorCode
    ) {}

    public AzureProbeResult testAzureSpeech(String rawRegionOrUrl, String apiKey) {
        String region;
        try {
            region = ShadowingRuntimeSettingsService.parseAzureRegion(rawRegionOrUrl);
        } catch (Exception ex) {
            return new AzureProbeResult(false, 0, 0, "", ex.getMessage(), "INVALID_REGION");
        }
        var r = prober.testAzureSpeech(region, apiKey);
        return new AzureProbeResult(r.ok(), r.statusCode(), r.latencyMs(), r.region(), r.message(), r.errorCode());
    }
}
