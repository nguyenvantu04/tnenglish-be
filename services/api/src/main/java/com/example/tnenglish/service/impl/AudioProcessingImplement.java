package com.example.tnenglish.service.impl;

import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.service.interfaces.AudioProcessingService;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import com.example.tnenglish.dto.request.DictationSentenceRequest;

@Service
@Slf4j
public class AudioProcessingImplement implements AudioProcessingService {

    private final Path uploadDir;
    private final String ytDlpPath;
    private final String ffmpegPath;
    private final ExecutorService executor = Executors.newCachedThreadPool();

    private static final Pattern YOUTUBE_URL_PATTERN = Pattern.compile(
            "^(https?://)?(www\\.)?(youtube\\.com/watch\\?v=|youtu\\.be/)[a-zA-Z0-9_-]{11}.*$"
    );
    private static final Pattern HTML_TAG_PATTERN = Pattern.compile("<[^>]+>");
    private static final Pattern WHITESPACE_PATTERN = Pattern.compile("\\s+");
    private static final Pattern NUMERIC_ENTITY_PATTERN = Pattern.compile("&#(x?[0-9A-Fa-f]+);?");
    private static final Pattern LEADING_CAPTION_MARKER_PATTERN = Pattern.compile("^(?:\\s*>\\s*)+");
    private static final Pattern INLINE_TIMESTAMP_PATTERN = Pattern.compile("<\\d{2}:\\d{2}:\\d{2}[.,]\\d{3}>");
    private static final long DOWNLOAD_TIMEOUT_SECONDS = 300;
    private static final long TITLE_TIMEOUT_SECONDS = 30;
    private static final long SPLIT_TIMEOUT_SECONDS = 60;

    public AudioProcessingImplement(
            @Value("${app.dictation.upload-dir:./uploads/dictation}") String uploadDir,
            @Value("${app.dictation.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.dictation.ffmpeg-path:ffmpeg}") String ffmpegPath) {
        this.uploadDir = Paths.get(uploadDir).toAbsolutePath().normalize();
        this.ytDlpPath = ytDlpPath;
        this.ffmpegPath = ffmpegPath;
    }

    @PostConstruct
    void init() {
        try {
            Files.createDirectories(uploadDir);
        } catch (IOException e) {
            throw new RuntimeException("Không thể tạo thư mục dictation: " + uploadDir, e);
        }
    }

    @Override
    public String downloadAudio(String youtubeUrl, Long lessonId) {
        validateYoutubeUrl(youtubeUrl);

        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId));
        createDirectory(lessonDir);

        Path outputFile = lessonDir.resolve("full.mp3");

        ProcessBuilder pb = new ProcessBuilder(
                ytDlpPath,
                "-x",
                "--audio-format", "mp3",
                "--audio-quality", "5",
                "-o", outputFile.toString(),
                "--no-playlist",
                youtubeUrl
        );
        pb.redirectErrorStream(true);

        runProcess(pb, DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp download", ErrorCode.DICTATION_DOWNLOAD_FAILED);

        if (!Files.exists(outputFile)) {
            throw new AppException(ErrorCode.DICTATION_DOWNLOAD_FAILED);
        }

        log.info("Tải audio thành công: {}", outputFile);
        return "dictation/" + lessonId + "/full.mp3";
    }

    @Override
    public String downloadThumbnail(String youtubeUrl, Long lessonId) {
        validateYoutubeUrl(youtubeUrl);

        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId));
        createDirectory(lessonDir);

        Path outputFile = lessonDir.resolve("thumbnail.%(ext)s");

        ProcessBuilder pb = new ProcessBuilder(
                ytDlpPath,
                "--write-thumbnail",
                "--skip-download",
                "--convert-thumbnails", "jpg",
                "-o", outputFile.toString(),
                "--no-playlist",
                youtubeUrl
        );
        pb.redirectErrorStream(true);

        try {
            runProcess(pb, DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp thumbnail", ErrorCode.DICTATION_DOWNLOAD_FAILED);
        } catch (AppException e) {
            log.warn("Thumbnail không tải được, bỏ qua");
            return null;
        }

        Path thumbFile = lessonDir.resolve("thumbnail.jpg");
        if (!Files.exists(thumbFile)) {
            log.warn("Thumbnail không tải được, bỏ qua");
            return null;
        }

        return "dictation/" + lessonId + "/thumbnail.jpg";
    }

    @Override
    public String splitSentence(String fullAudioRelativePath, double startTime, double endTime,
                                Long lessonId, int orderIndex) {
        Path fullAudioPath = uploadDir.getParent().resolve(fullAudioRelativePath);

        if (!Files.exists(fullAudioPath)) {
            throw new AppException(ErrorCode.DICTATION_AUDIO_NOT_FOUND);
        }

        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId));
        createDirectory(lessonDir);

        String fileName = String.format("sentence-%02d.mp3", orderIndex);
        Path outputFile = lessonDir.resolve(fileName);

        ProcessBuilder pb = new ProcessBuilder(
                ffmpegPath,
                "-y",
                "-i", fullAudioPath.toString(),
                "-ss", String.valueOf(startTime),
                "-to", String.valueOf(endTime),
                "-c", "copy",
                outputFile.toString()
        );
        pb.redirectErrorStream(true);

        runProcess(pb, SPLIT_TIMEOUT_SECONDS, "ffmpeg split", ErrorCode.DICTATION_SPLIT_FAILED);

        if (!Files.exists(outputFile)) {
            throw new AppException(ErrorCode.DICTATION_SPLIT_FAILED);
        }

        log.info("Cắt câu {} thành công: {}", orderIndex, outputFile);
        return "dictation/" + lessonId + "/" + fileName;
    }

    private void validateYoutubeUrl(String url) {
        if (url == null || !YOUTUBE_URL_PATTERN.matcher(url).matches()) {
            throw new AppException(ErrorCode.DICTATION_INVALID_YOUTUBE_URL);
        }
    }

    private void createDirectory(Path dir) {
        try {
            Files.createDirectories(dir);
        } catch (IOException e) {
            throw new AppException(ErrorCode.FILE_UPLOAD_FAILED);
        }
    }

    private void runProcess(ProcessBuilder pb, long timeoutSeconds, String taskName, ErrorCode errorCode) {
        try {
            Process process = pb.start();

            // Đọc output ở thread riêng để tránh pipe buffer deadlock khi process treo
            Future<String> outputFuture = executor.submit(() -> {
                StringBuilder sb = new StringBuilder();
                try (BufferedReader reader = new BufferedReader(new InputStreamReader(process.getInputStream()))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        sb.append(line).append("\n");
                    }
                }
                return sb.toString();
            });

            boolean finished = process.waitFor(timeoutSeconds, TimeUnit.SECONDS);
            if (!finished) {
                process.destroyForcibly();
                outputFuture.cancel(true);
                throw new AppException(ErrorCode.DICTATION_PROCESS_TIMEOUT);
            }

            String output = outputFuture.get(5, TimeUnit.SECONDS);
            int exitCode = process.exitValue();
            if (exitCode != 0) {
                log.error("{} thất bại (exit {}): {}", taskName, exitCode, output);
                throw new AppException(errorCode);
            }

        } catch (AppException e) {
            throw e;
        } catch (IOException e) {
            log.error("{} không thể chạy: {}", taskName, e.getMessage());
            throw new AppException(errorCode);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AppException(errorCode);
        } catch (ExecutionException | TimeoutException e) {
            log.error("{} đọc output lỗi: {}", taskName, e.getMessage());
            throw new AppException(errorCode);
        }
    }


    @Override
    public String downloadSubtitles(String youtubeUrl, Long lessonId) {
        validateYoutubeUrl(youtubeUrl);

        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId));
        createDirectory(lessonDir);


        String sub = tryDownloadSubtitles(youtubeUrl, lessonDir, "en", true);
        if (sub != null) return sub;

        return tryDownloadSubtitles(youtubeUrl, lessonDir, "en", false);
    }

    @Override
    public String fetchYoutubeTitle(String youtubeUrl) {
        validateYoutubeUrl(youtubeUrl);

        ProcessBuilder pb = new ProcessBuilder(
                ytDlpPath,
                "--no-playlist",
                "--skip-download",
                "--quiet",
                "--no-warnings",
                "--print", "title",
                youtubeUrl
        );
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
            try (BufferedReader reader = new BufferedReader(new InputStreamReader(process.getInputStream()))) {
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

    private String tryDownloadSubtitles(String youtubeUrl, Path lessonDir, String lang, boolean autoGenerated) {
        // Output template: subs.<lang>.%(ext)s  → yt-dlp sẽ tạo .vtt hoặc .srt
        String outTemplate = lessonDir.resolve("subs." + lang + ".%(ext)s").toString();

        java.util.List<String> args = new java.util.ArrayList<>();
        args.add(ytDlpPath);
        args.add("--write-subs");
        if (autoGenerated) {
            args.add("--write-auto-sub");
        }
        args.add("--sub-lang");
        args.add(lang);
        args.add("--sub-format");
        args.add("vtt/srt/best");
        args.add("--skip-download");
        args.add("-o");
        args.add(outTemplate);
        args.add("--no-playlist");
        args.add(youtubeUrl);

        ProcessBuilder pb = new ProcessBuilder(args);
        pb.redirectErrorStream(true);

        try {
            runProcess(pb, DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp subtitles", ErrorCode.DICTATION_DOWNLOAD_FAILED);
        } catch (AppException ex) {
            return null;
        }

        // Tìm file thực tế đã tải (có thể là .vtt hoặc .srt)
        try (var ds = Files.newDirectoryStream(lessonDir, "subs." + lang + ".*")) {
            for (Path p : ds) {
                String name = p.getFileName().toString().toLowerCase();
                if (name.endsWith(".vtt") || name.endsWith(".srt")) {
                    String lid = lessonDir.getFileName().toString();
                    return "dictation/" + lid + "/" + p.getFileName();
                }
            }
        } catch (IOException ignored) {}

        return null;
    }

    @Override
    public List<SubtitleCue> parseSubtitles(String relativeSubPath) {
        if (relativeSubPath == null) return List.of();

        Path fullPath = uploadDir.getParent().resolve(relativeSubPath);
        if (!Files.exists(fullPath)) {
            throw new AppException(ErrorCode.DICTATION_AUDIO_NOT_FOUND);
        }

        try {
            String content = Files.readString(fullPath, java.nio.charset.StandardCharsets.UTF_8);
            String lowerName = relativeSubPath.toLowerCase();

            if (lowerName.endsWith(".vtt") || content.toLowerCase().startsWith("webvtt")) {
                return parseVtt(content);
            } else {
                return parseSrt(content);
            }
        } catch (IOException e) {
            log.error("Không đọc được file phụ đề: {}", relativeSubPath, e);
            throw new AppException(ErrorCode.DICTATION_SUBTITLE_PARSE_FAILED);
        }
    }

    private record RawCue(double start, double end, List<String> textLines) {}

    private List<SubtitleCue> parseVtt(String content) {
        String[] lines = content.split("\\r?\\n");

        List<RawCue> rawCues = new ArrayList<>();
        boolean rolling = false;
        int i = 0;
        while (i < lines.length) {
            if (lines[i].contains("-->")) {
                Timing t = parseTimingLine(lines[i].trim());
                i++;
                List<String> textLines = new ArrayList<>();
                while (i < lines.length && !lines[i].isEmpty()) {
                    if (INLINE_TIMESTAMP_PATTERN.matcher(lines[i]).find()) {
                        rolling = true;
                    }
                    textLines.add(lines[i]);
                    i++;
                }
                rawCues.add(new RawCue(t.start, t.end, textLines));
                continue;
            }
            i++;
        }

        List<SubtitleCue> cues = new ArrayList<>();
        String prevText = null;
        for (RawCue rc : rawCues) {
            StringBuilder buf = new StringBuilder();
            for (String raw : rc.textLines()) {
                if (rolling && !INLINE_TIMESTAMP_PATTERN.matcher(raw).find()) {
                    continue;
                }
                String txt = stripVttTags(raw);
                if (txt.isBlank()) continue;
                if (buf.length() > 0) buf.append(" ");
                buf.append(txt);
            }
            String text = buf.toString().trim();
            if (text.isBlank()) continue;
            if (text.equals(prevText)) continue; // khử trùng lặp liền kề
            cues.add(new SubtitleCue(rc.start(), rc.end(), text));
            prevText = text;
        }
        return cues;
    }

    private List<SubtitleCue> parseSrt(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        String[] blocks = content.split("\\r?\\n\\r?\\n");
        for (String block : blocks) {
            String[] lines = block.split("\\r?\\n");
            if (lines.length < 2) continue;

            // Dòng 0: index (bỏ qua), dòng 1: timing
            String timingLine = null;
            int textStart = 1;
            if (lines[0].trim().matches("\\d+")) {
                timingLine = lines.length > 1 ? lines[1] : null;
                textStart = 2;
            } else {
                timingLine = lines[0];
                textStart = 1;
            }
            if (timingLine == null || !timingLine.contains("-->")) continue;

            Timing t = parseTimingLine(timingLine);
            StringBuilder text = new StringBuilder();
            for (int k = textStart; k < lines.length; k++) {
                String txt = cleanText(lines[k]);
                if (!txt.isBlank()) {
                    if (text.length() > 0) text.append(" ");
                    text.append(txt);
                }
            }
            if (text.length() > 0) {
                cues.add(new SubtitleCue(t.start, t.end, text.toString().trim()));
            }
        }
        return cues;
    }

    private record Timing(double start, double end) {}

    private Timing parseTimingLine(String line) {

        String[] parts = line.split("-->");
        if (parts.length < 2) return new Timing(0, 0);

        double start = parseTimeToSeconds(firstToken(parts[0]));
        double end = parseTimeToSeconds(firstToken(parts[1]));
        return new Timing(start, end);
    }

    private String firstToken(String s) {
        String trimmed = s.trim();
        int sp = trimmed.indexOf(' ');
        return sp >= 0 ? trimmed.substring(0, sp) : trimmed;
    }

    private double parseTimeToSeconds(String timeStr) {
        timeStr = timeStr.replace(',', '.');
        String[] hms = timeStr.split(":");
        try {
            if (hms.length == 3) {
                int h = Integer.parseInt(hms[0]);
                int m = Integer.parseInt(hms[1]);
                double s = Double.parseDouble(hms[2]);
                return h * 3600 + m * 60 + s;
            } else if (hms.length == 2) {
                int m = Integer.parseInt(hms[0]);
                double s = Double.parseDouble(hms[1]);
                return m * 60 + s;
            }
        } catch (NumberFormatException ignored) {}
        return 0;
    }

    private String stripVttTags(String line) {
        return cleanText(line);
    }

    private String cleanText(String text) {
        if (text == null) return "";

        String cleaned = decodeHtmlEntities(text);
        cleaned = HTML_TAG_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = LEADING_CAPTION_MARKER_PATTERN.matcher(cleaned).replaceAll("");
        return WHITESPACE_PATTERN.matcher(cleaned).replaceAll(" ").trim();
    }

    private String decodeHtmlEntities(String text) {
        String decoded = text;
        for (int i = 0; i < 3; i++) {
            String once = decodeHtmlEntitiesOnce(decoded);
            if (once.equals(decoded)) {
                return once;
            }
            decoded = once;
        }
        return decoded;
    }

    private String decodeHtmlEntitiesOnce(String text) {
        String decoded = text.replaceAll("(?i)&nbsp(?:;|\\b)", " ")
                .replaceAll("(?i)&amp(?:;|\\b)", "&")
                .replaceAll("(?i)&lt(?:;|\\b)", "<")
                .replaceAll("(?i)&gt(?:;|\\b)", ">")
                .replaceAll("(?i)&quot(?:;|\\b)", "\"")
                .replaceAll("(?i)&apos(?:;|\\b)", "'")
                .replace("&#39;", "'");

        Matcher matcher = NUMERIC_ENTITY_PATTERN.matcher(decoded);
        StringBuilder result = new StringBuilder();
        while (matcher.find()) {
            String rawCode = matcher.group(1);
            try {
                int codePoint = rawCode.startsWith("x") || rawCode.startsWith("X")
                        ? Integer.parseInt(rawCode.substring(1), 16)
                        : Integer.parseInt(rawCode);
                matcher.appendReplacement(result, Matcher.quoteReplacement(new String(Character.toChars(codePoint))));
            } catch (IllegalArgumentException ex) {
                matcher.appendReplacement(result, Matcher.quoteReplacement(matcher.group(0)));
            }
        }
        matcher.appendTail(result);
        return result.toString();
    }

    private String normalizeTranscript(String text) {
        if (text == null) return "";
        return text.replaceAll("\\s+", " ").trim();
    }

    @Override
    public List<DictationSentenceRequest> cuesToDictationSentences(List<SubtitleCue> cues) {
        List<DictationSentenceRequest> sentences = new ArrayList<>();
        if (cues == null || cues.isEmpty()) return sentences;

        StringBuilder buf = new StringBuilder();
        double segStart = -1;
        double lastEnd = 0;
        int words = 0;

        String enders = ".!?。！？…";

        for (SubtitleCue cue : cues) {
            String t = cleanText(cue.text());
            if (t.isBlank()) {
                lastEnd = cue.endTime();
                continue;
            }

            if (segStart < 0) segStart = cue.startTime();
            if (buf.length() > 0) buf.append(" ");
            buf.append(t);
            words += t.split("\\s+").length;
            lastEnd = cue.endTime();

            boolean cut = false;
            char last = t.charAt(t.length() - 1);
            if (enders.indexOf(last) >= 0) cut = true;
            if (words >= 12) cut = true; // heuristic: ~12-18 từ một câu

            if (cut) {
                String transcript = normalizeTranscript(buf.toString());
                if (!transcript.isBlank()) {
                    sentences.add(new DictationSentenceRequest(
                            sentences.size() + 1,
                            segStart,
                            lastEnd,
                            transcript
                    ));
                }
                buf.setLength(0);
                words = 0;
                segStart = -1;
            }
        }

        if (buf.length() > 0) {
            String transcript = normalizeTranscript(buf.toString());
            if (!transcript.isBlank()) {
                sentences.add(new DictationSentenceRequest(
                        sentences.size() + 1,
                        segStart >= 0 ? segStart : lastEnd - Math.min(3, lastEnd),
                        lastEnd,
                        transcript
                ));
            }
        }

        return sentences;
    }
}
