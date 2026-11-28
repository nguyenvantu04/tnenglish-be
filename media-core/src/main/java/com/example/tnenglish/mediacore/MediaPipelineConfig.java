package com.example.tnenglish.mediacore;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/** Cấu hình bất biến cho một lần chạy pipeline xử lý media (YouTube / Upload Audio → CBR MP3 → STT → Wav2Vec2 → VAD). */
public record MediaPipelineConfig(
        String ytDlpPath,
        String ffmpegPath,
        String jsRuntimes,
        String remoteComponents,
        String cookiesFile,
        String cookiesFromBrowser,
        String proxy,
        String potProviderUrl,
        String playerClients,
        boolean forceIpv4,
        double sleepRequestsSeconds,
        String sttTranscriptionsUrl,
        String sttApiKey,
        String sttModel,
        boolean forcedAlignmentEnabled,
        Path forcedAlignmentModelPath,
        boolean forcedAlignmentAutoDownload
) {
    public static final String DEFAULT_STT_URL = "https://api.groq.com/openai/v1/audio/transcriptions";
    public static final String DEFAULT_STT_MODEL = "whisper-large-v3-turbo";

    public List<String> clientStrategies() {
        List<String> strategies = new ArrayList<>();
        String effectiveClients = sanitizeOption(playerClients);
        if (!effectiveClients.isEmpty()) {
            strategies.add(effectiveClients);
        }
        strategies.add("");
        strategies.add("tv,web_safari,mweb");
        strategies.add("android_vr,ios");
        return strategies;
    }

    public List<String> buildYtDlpBaseCommand(String playerClientOverride) {
        List<String> cmd = new ArrayList<>();
        String bin = sanitizeOption(ytDlpPath);
        cmd.add(bin.isEmpty() ? "yt-dlp" : bin);
        cmd.add("--encoding");
        cmd.add("utf-8");
        cmd.add("--no-playlist");

        if (forceIpv4) {
            cmd.add("--force-ipv4");
        }
        if (sleepRequestsSeconds > 0.0) {
            cmd.add("--sleep-requests");
            cmd.add(sleepRequestsSeconds == Math.rint(sleepRequestsSeconds)
                    ? String.valueOf((long) sleepRequestsSeconds)
                    : String.valueOf(sleepRequestsSeconds));
        }
        String js = sanitizeOption(jsRuntimes);
        if (!js.isEmpty()) {
            cmd.add("--js-runtimes");
            cmd.add(js);
        }
        String rc = sanitizeOption(remoteComponents);
        if (!rc.isEmpty()) {
            cmd.add("--remote-components");
            cmd.add(rc);
        }
        String cFile = sanitizeOption(cookiesFile);
        String cBrowser = sanitizeOption(cookiesFromBrowser);
        if (!cFile.isEmpty()) {
            Path p = Path.of(cFile).toAbsolutePath().normalize();
            if (Files.isRegularFile(p)) {
                cmd.add("--cookies");
                cmd.add(p.toString());
            }
        } else if (!cBrowser.isEmpty()) {
            cmd.add("--cookies-from-browser");
            cmd.add(cBrowser);
        }
        String px = sanitizeOption(proxy);
        if (!px.isEmpty()) {
            cmd.add("--proxy");
            cmd.add(px);
        }
        String pot = sanitizeOption(potProviderUrl);
        if (!pot.isEmpty()) {
            cmd.add("--extractor-args");
            cmd.add("youtubepot-bgutilhttp:base_url=" + pot);
        }
        if (playerClientOverride != null && !playerClientOverride.isBlank()) {
            String pc = sanitizeOption(playerClientOverride);
            if (!pc.isEmpty()) {
                cmd.add("--extractor-args");
                cmd.add("youtube:player_client=" + pc);
            }
        }
        return cmd;
    }

    public String effectiveFfmpegPath() {
        String ff = sanitizeOption(ffmpegPath);
        return ff.isEmpty() ? "ffmpeg" : ff;
    }

    public String effectiveSttUrl() {
        return (sttTranscriptionsUrl == null || sttTranscriptionsUrl.isBlank())
                ? DEFAULT_STT_URL
                : sttTranscriptionsUrl.trim();
    }

    public String effectiveSttModel() {
        return (sttModel == null || sttModel.isBlank())
                ? DEFAULT_STT_MODEL
                : sttModel.trim();
    }

    public static String sanitizeOption(String value) {
        if (value == null) return "";
        String trimmed = value.trim();
        if (trimmed.isEmpty() || trimmed.startsWith("-") || trimmed.chars().anyMatch(Character::isISOControl)) {
            return "";
        }
        return trimmed;
    }
}
