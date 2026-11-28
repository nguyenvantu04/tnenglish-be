package com.example.tnenglish.dictationworker.operations;

import com.example.tnenglish.mediacore.OpenAiSttProber;
import org.springframework.stereotype.Service;

import java.util.List;

/** Spring bean uỷ quyền cho {@link OpenAiSttProber} trong {@code tnenglish-media-core}. */
@Service
public class DictationSttProbeService {

    private final OpenAiSttProber prober = new OpenAiSttProber();

    public record SttModelListResult(
            boolean ok, int statusCode, long latencyMs, String host,
            List<String> models, int totalModelsCount, String errorCode, String errorMessage
    ) {
    }

    public record SttProbeResult(
            boolean ok, int statusCode, long latencyMs, String host, String requestedModel,
            boolean supportsVerboseJson, boolean supportsSegments, boolean supportsWords,
            String preview, String errorCode, String errorMessage
    ) {
    }

    public record YtDlpProbeResult(
            boolean ok, String ytDlpVersion, String denoVersion,
            boolean cookiesFileConfigured, boolean cookiesFileReadable, String cookiesFromBrowser,
            boolean potProviderConfigured, boolean potProviderReachable, String message
    ) {
    }

    public SttModelListResult fetchSttModels(String rawBaseUrl, String apiKey) {
        var r = prober.fetchSttModels(rawBaseUrl, apiKey);
        return new SttModelListResult(r.ok(), r.statusCode(), r.latencyMs(), r.host(),
                r.models(), r.totalModelsCount(), r.errorCode(), r.errorMessage());
    }

    public SttProbeResult testSttTranscription(String rawBaseUrl, String apiKey, String rawModel) {
        var r = prober.testSttTranscription(rawBaseUrl, apiKey, rawModel);
        return new SttProbeResult(r.ok(), r.statusCode(), r.latencyMs(), r.host(), r.requestedModel(),
                r.supportsVerboseJson(), r.supportsSegments(), r.supportsWords(),
                r.preview(), r.errorCode(), r.errorMessage());
    }

    public YtDlpProbeResult testYtDlpEnvironment(
            String ytDlpPath, String jsRuntimes, String cookiesFile, String cookiesFromBrowser, String potProviderUrl
    ) {
        var r = prober.testYtDlpEnvironment(ytDlpPath, jsRuntimes, cookiesFile, cookiesFromBrowser, potProviderUrl);
        return new YtDlpProbeResult(r.ok(), r.ytDlpVersion(), r.denoVersion(),
                r.cookiesFileConfigured(), r.cookiesFileReadable(), r.cookiesFromBrowser(),
                r.potProviderConfigured(), r.potProviderReachable(), r.message());
    }

    public static String normalizeAndValidateBaseUrl(String raw) {
        return OpenAiSttProber.normalizeAndValidateBaseUrl(raw);
    }

    public static boolean isLocalBaseUrl(String baseUrl) {
        return OpenAiSttProber.isLocalBaseUrl(baseUrl);
    }

    public static String hostOf(String url) {
        return OpenAiSttProber.hostOf(url);
    }
}
