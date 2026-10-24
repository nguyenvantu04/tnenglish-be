package com.example.tnenglish.dictationworker.service.impl;

import com.example.tnenglish.dictationworker.exception.DictationErrorCode;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.dictationworker.service.interfaces.AudioProcessingService;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.util.HtmlUtils;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.concurrent.TimeUnit;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Tiện ích YouTube còn lại của api.
 *
 * <p>Trước đây lớp này ôm toàn bộ pipeline media (yt-dlp tải audio, ffmpeg cắt khoảng lặng,
 * Groq Whisper, tách câu, nạp chồng thuật toán với worker). Từ khi media do
 * {@code dictation-service} xử lý (một luồng duy nhất), api chỉ còn đúng một việc: lấy tiêu đề
 * video khi admin tạo bài. Toàn bộ phần media đã bị xoá — không còn bản sao thứ hai để lệch.
 */
@Service
@Slf4j
public class AudioProcessingImplement implements AudioProcessingService {

    private static final long TITLE_TIMEOUT_SECONDS = 60;

    private static final Pattern YOUTUBE_URL_PATTERN = Pattern.compile(
            "^(https?://)?(www\\.)?(youtube\\.com/watch\\?v=|youtu\\.be/)[a-zA-Z0-9_-]{11}.*$"
    );
    private static final Pattern YOUTUBE_VIDEO_ID_PATTERN = Pattern.compile(
            "(?:youtube\\.com/(?:[^/]+/.*|(?:v|e(?:mbed)?)/|.*[?&]v=)|youtu\\.be/)([a-zA-Z0-9_-]{11})"
    );
    private static final Pattern HTML_TAG_PATTERN = Pattern.compile("<[^>]+>");
    private static final Pattern WHITESPACE_PATTERN = Pattern.compile("\\s+");
    private static final Pattern LEADING_CAPTION_MARKER_PATTERN = Pattern.compile("^(?:\\s*>\\s*)+");
    private static final Pattern SOUND_EVENT_PATTERN = Pattern.compile(
            "(?i)\\[(?:music|applause|laughter|snicker|cheering|gasp|sigh|groan|screaming|silence|audio|sound|bell|chime|cough|coughing|ambient sounds|theme song|intro music|outro music|background music)[^\\]]*\\]|\\((?:music|applause|laughter|snicker|cheering|gasp|sigh|groan|screaming|silence|audio|sound|bell|chime|cough|coughing)[^\\)]*\\)"
    );

    private final String ytDlpPath;
    private final Path uploadRoot;

    public AudioProcessingImplement(
            @Value("${app.dictation.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.upload.dir:./uploads}") String uploadRoot) {
        this.ytDlpPath = ytDlpPath;
        this.uploadRoot = Paths.get(uploadRoot).toAbsolutePath().normalize();
    }

    /**
     * Giữ thư mục upload luôn tồn tại (nhiều luồng khác của api ghi vào đây).
     */
    @PostConstruct
    void ensureUploadRoot() {
        try {
            Files.createDirectories(uploadRoot);
        } catch (IOException e) {
            log.warn("Không tạo được thư mục upload {}: {}", uploadRoot, e.getMessage());
        }
    }

    @Override
    public String fetchYoutubeTitle(String youtubeUrl) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        validateYoutubeUrl(cleanUrl);

        ProcessBuilder pb = new ProcessBuilder(
                ytDlpPath,
                "--encoding", "utf-8",
                "--extractor-args", "youtube:player_client=android",
                "--no-playlist",
                "--skip-download",
                "--quiet",
                "--no-warnings",
                "--print", "title",
                cleanUrl
        );
        pb.environment().put("PYTHONIOENCODING", "utf-8");
        pb.redirectErrorStream(true);

        try {
            Process process = pb.start();
            boolean finished = process.waitFor(TITLE_TIMEOUT_SECONDS, TimeUnit.SECONDS);
            if (!finished) {
                process.destroyForcibly();
                log.warn("yt-dlp lấy tiêu đề quá thời gian cho URL: {}", youtubeUrl);
                return null;
            }

            StringBuilder output = new StringBuilder();
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                String line;
                while ((line = reader.readLine()) != null) {
                    output.append(line).append("\n");
                }
            }

            if (process.exitValue() != 0) {
                log.warn("yt-dlp không lấy được tiêu đề cho URL {}: {}", youtubeUrl, output);
                return null;
            }

            String title = cleanText(output.toString());
            return title.isBlank() ? null : title;
        } catch (IOException e) {
            log.warn("Không thể chạy yt-dlp để lấy tiêu đề: {}", e.getMessage());
            return null;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        }
    }

    private String normalizeYoutubeUrl(String url) {
        if (url == null) {
            return null;
        }
        Matcher m = YOUTUBE_VIDEO_ID_PATTERN.matcher(url);
        if (m.find()) {
            return "https://www.youtube.com/watch?v=" + m.group(1);
        }
        return url;
    }

    private void validateYoutubeUrl(String url) {
        if (url == null || !YOUTUBE_URL_PATTERN.matcher(url).matches()) {
            throw new AppException(DictationErrorCode.DICTATION_INVALID_YOUTUBE_URL);
        }
    }

    private String cleanText(String text) {
        if (text == null) {
            return "";
        }

        String cleaned = SOUND_EVENT_PATTERN.matcher(text).replaceAll("");
        cleaned = HtmlUtils.htmlUnescape(cleaned);
        cleaned = cleaned.replace('\u00A0', ' ');
        cleaned = HTML_TAG_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = LEADING_CAPTION_MARKER_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = WHITESPACE_PATTERN.matcher(cleaned).replaceAll(" ").trim();
        if (!cleaned.matches(".*[\\p{L}\\p{N}].*")) {
            return "";
        }
        return cleaned;
    }
}
