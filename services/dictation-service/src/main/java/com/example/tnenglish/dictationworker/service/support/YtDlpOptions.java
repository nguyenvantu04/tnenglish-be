package com.example.tnenglish.dictationworker.service.support;

import com.example.tnenglish.dictationworker.operations.DictationRuntimeSettingsService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Component;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/**
 * Cấu hình chống chặn bot của YouTube cho {@code yt-dlp}, dùng chung giữa
 * {@code MediaProcessingService} và {@code AudioProcessingImplement}.
 *
 * <p><b>Vì sao thay đổi:</b> trước đây code ép cứng {@code youtube:player_client=android},
 * nhưng YouTube hiện chặn client {@code android} nếu thiếu PO Token (trả lỗi
 * "Sign in to confirm you're not a bot" / HTTP 403). Thay vào đó, ta để {@code yt-dlp}
 * dùng JS runtime {@code deno} + EJS solver, ép IPv4, giãn nhịp request, tự động fallback
 * qua nhiều {@code player_client}, và mở sẵn tuỳ chọn cookies / proxy / PO Token provider
 * ({@code bgutil-ytdlp-pot-provider}) qua biến môi trường hoặc {@code application.yaml}.
 */
@Component
public class YtDlpOptions {

    private static final Logger log = LoggerFactory.getLogger(YtDlpOptions.class);

    private final String ytDlpPath;
    private final String jsRuntimes;
    private final String remoteComponents;
    private final String cookiesFile;
    private final String cookiesFromBrowser;
    private final String proxy;
    private final String potProviderUrl;
    private final String playerClients;
    private final boolean forceIpv4;
    private final double sleepRequestsSeconds;
    @Nullable
    private final DictationRuntimeSettingsService runtimeSettings;

    public YtDlpOptions(
            String ytDlpPath,
            String jsRuntimes,
            String remoteComponents,
            String cookiesFile,
            String cookiesFromBrowser,
            String proxy,
            String potProviderUrl,
            String playerClients,
            boolean forceIpv4,
            double sleepRequestsSeconds) {
        this(ytDlpPath, jsRuntimes, remoteComponents, cookiesFile, cookiesFromBrowser,
                proxy, potProviderUrl, playerClients, forceIpv4, sleepRequestsSeconds, null);
    }

    @Autowired
    public YtDlpOptions(
            @Value("${app.dictation.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.dictation.yt-dlp.js-runtimes:deno}") String jsRuntimes,
            @Value("${app.dictation.yt-dlp.remote-components:ejs:github}") String remoteComponents,
            @Value("${app.dictation.yt-dlp.cookies-file:}") String cookiesFile,
            @Value("${app.dictation.yt-dlp.cookies-from-browser:}") String cookiesFromBrowser,
            @Value("${app.dictation.yt-dlp.proxy:}") String proxy,
            @Value("${app.dictation.yt-dlp.pot-provider-url:}") String potProviderUrl,
            @Value("${app.dictation.yt-dlp.player-clients:}") String playerClients,
            @Value("${app.dictation.yt-dlp.force-ipv4:true}") boolean forceIpv4,
            @Value("${app.dictation.yt-dlp.sleep-requests:1}") double sleepRequestsSeconds,
            @Autowired(required = false) @Nullable DictationRuntimeSettingsService runtimeSettings) {
        this.ytDlpPath = isBlank(ytDlpPath) ? "yt-dlp" : sanitizeOption(ytDlpPath);
        this.jsRuntimes = sanitizeOption(jsRuntimes);
        this.remoteComponents = sanitizeOption(remoteComponents);
        this.cookiesFile = sanitizeOption(cookiesFile);
        this.cookiesFromBrowser = sanitizeOption(cookiesFromBrowser);
        this.proxy = sanitizeOption(proxy);
        this.potProviderUrl = sanitizeOption(potProviderUrl);
        this.playerClients = sanitizeOption(playerClients);
        this.forceIpv4 = forceIpv4;
        this.sleepRequestsSeconds = Math.max(0.0, sleepRequestsSeconds);
        this.runtimeSettings = runtimeSettings;
    }

    /** Cấu hình mặc định tối giản cho unit test không qua Spring context. */
    public static YtDlpOptions defaults(String ytDlpPath) {
        return new YtDlpOptions(ytDlpPath, "deno", "ejs:github", "", "", "", "", "", true, 1.0);
    }

    public String ytDlpPath() {
        return ytDlpPath;
    }

    /**
     * Danh sách chiến lược {@code youtube:player_client} sẽ thử tuần tự khi tải video:
     * <ul>
     *   <li>Nếu admin cấu hình tường minh {@code app.dictation.yt-dlp.player-clients} ⇒ thử nó trước;</li>
     *   <li>Chiến lược mặc định ({@code ""}) ⇒ để {@code yt-dlp} + {@code deno} tự chọn chuỗi client chuẩn;</li>
     *   <li>Fallback 1: {@code tv,web_safari,mweb};</li>
     *   <li>Fallback 2: {@code android_vr,ios}.</li>
     * </ul>
     */
    public List<String> clientStrategies() {
        List<String> strategies = new ArrayList<>();
        String effectiveClients = sanitizeOption(runtimeSettings != null
                ? runtimeSettings.ytdlpPlayerClients() : playerClients);
        if (!effectiveClients.isEmpty()) {
            strategies.add(effectiveClients);
        }
        strategies.add("");
        strategies.add("tv,web_safari,mweb");
        strategies.add("android_vr,ios");
        return strategies;
    }

    /**
     * Khởi tạo danh sách tham số nền cho {@link ProcessBuilder}: binary, encoding, JS runtime,
     * IPv4, sleep-requests, cookies, proxy, PO Token provider và {@code player_client} (nếu có).
     */
    public List<String> baseCommand(String playerClientOverride) {
        boolean effectiveIpv4 = runtimeSettings != null ? runtimeSettings.ytdlpForceIpv4() : forceIpv4;
        double effectiveSleep = runtimeSettings != null ? runtimeSettings.ytdlpSleepRequests() : sleepRequestsSeconds;
        String effectiveCookiesFile = sanitizeOption(runtimeSettings != null
                ? runtimeSettings.ytdlpCookiesFile() : cookiesFile);
        String effectiveBrowser = sanitizeOption(runtimeSettings != null
                ? runtimeSettings.ytdlpCookiesFromBrowser() : cookiesFromBrowser);
        String effectiveProxy = sanitizeOption(runtimeSettings != null
                ? runtimeSettings.ytdlpProxy() : proxy);
        String effectivePot = sanitizeOption(runtimeSettings != null
                ? runtimeSettings.ytdlpPotProviderUrl() : potProviderUrl);

        List<String> cmd = new ArrayList<>();
        cmd.add(ytDlpPath);
        cmd.add("--encoding");
        cmd.add("utf-8");
        cmd.add("--no-playlist");

        if (effectiveIpv4) {
            cmd.add("--force-ipv4");
        }
        if (effectiveSleep > 0.0) {
            cmd.add("--sleep-requests");
            cmd.add(formatSleep(effectiveSleep));
        }
        if (!jsRuntimes.isEmpty()) {
            cmd.add("--js-runtimes");
            cmd.add(jsRuntimes);
        }
        if (!remoteComponents.isEmpty()) {
            cmd.add("--remote-components");
            cmd.add(remoteComponents);
        }
        if (!effectiveCookiesFile.isEmpty()) {
            Path path = Path.of(effectiveCookiesFile).toAbsolutePath().normalize();
            if (Files.isRegularFile(path)) {
                cmd.add("--cookies");
                cmd.add(path.toString());
            } else {
                log.warn("File cookies yt-dlp không tồn tại ({}), bỏ qua --cookies", path);
            }
        } else if (!effectiveBrowser.isEmpty()) {
            cmd.add("--cookies-from-browser");
            cmd.add(effectiveBrowser);
        }
        if (!effectiveProxy.isEmpty()) {
            cmd.add("--proxy");
            cmd.add(effectiveProxy);
        }
        if (!effectivePot.isEmpty()) {
            cmd.add("--extractor-args");
            cmd.add("youtubepot-bgutilhttp:base_url=" + effectivePot);
        }
        if (playerClientOverride != null && !playerClientOverride.isBlank()) {
            cmd.add("--extractor-args");
            cmd.add("youtube:player_client=" + playerClientOverride.trim());
        }
        return cmd;
    }

    public ProcessBuilder createProcessBuilder(List<String> command) {
        ProcessBuilder pb = new ProcessBuilder(command);
        pb.environment().put("PYTHONIOENCODING", "utf-8");
        return pb;
    }

    private static String formatSleep(double seconds) {
        if (seconds == Math.rint(seconds)) {
            return String.valueOf((long) seconds);
        }
        return String.valueOf(seconds);
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }

    private static String sanitizeOption(String value) {
        if (value == null) {
            return "";
        }
        String trimmed = value.trim();
        if (trimmed.isEmpty() || trimmed.startsWith("-") || trimmed.chars().anyMatch(Character::isISOControl)) {
            return "";
        }
        return trimmed;
    }
}
