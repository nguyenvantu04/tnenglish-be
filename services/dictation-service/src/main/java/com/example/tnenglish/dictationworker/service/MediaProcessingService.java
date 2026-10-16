package com.example.tnenglish.dictationworker.service;

import com.example.tnenglish.dictationworker.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.dictationworker.message.DictationSentencePayload;
import com.example.tnenglish.dictationworker.message.DictationVideoDownloadMessage;
import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class MediaProcessingService {

    private static final Logger log = LoggerFactory.getLogger(MediaProcessingService.class);

    private static final Pattern YOUTUBE_URL_PATTERN = Pattern.compile(
            "^(https?://)?(www\\.)?(youtube\\.com/watch\\?v=|youtu\\.be/)[a-zA-Z0-9_-]{11}.*$"
    );
    private static final Pattern HTML_TAG_PATTERN = Pattern.compile("<[^>]+>");
    private static final Pattern WHITESPACE_PATTERN = Pattern.compile("\\s+");
    private static final Pattern NUMERIC_ENTITY_PATTERN = Pattern.compile("&#(x?[0-9A-Fa-f]+);?");
    private static final Pattern LEADING_CAPTION_MARKER_PATTERN = Pattern.compile("^(?:\\s*>\\s*)+");
    private static final Pattern INLINE_TIMESTAMP_PATTERN = Pattern.compile("<\\d{2}:\\d{2}:\\d{2}[.,]\\d{3}>");
    private static final long DOWNLOAD_TIMEOUT_SECONDS = 300;
    private static final long SPLIT_TIMEOUT_SECONDS = 60;

    private final Path uploadDir;
    private final String ytDlpPath;
    private final String ffmpegPath;
    private final ExecutorService processOutputExecutor = Executors.newCachedThreadPool();

    public MediaProcessingService(
            @Value("${app.dictation.upload-dir:../uploads/dictation}") String uploadDir,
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
            log.info("Dictation worker dùng thư mục media {}", uploadDir);
        } catch (IOException e) {
            throw new IllegalStateException("Không thể tạo thư mục media: " + uploadDir, e);
        }
    }

    @PreDestroy
    void shutdown() {
        processOutputExecutor.shutdownNow();
    }

    public DictationProcessingCompletedMessage process(DictationVideoDownloadMessage message) {
        if (message == null || message.lessonId() == null) {
            return DictationProcessingCompletedMessage.failed(null, null, "Message thiếu lessonId");
        }

        try {
            validateYoutubeUrl(message.youtubeUrl());
            String audioUrl = downloadAudio(message.youtubeUrl(), message.lessonId());
            String thumbnailUrl = downloadThumbnail(message.youtubeUrl(), message.lessonId());
            String subtitleUrl = downloadSubtitles(message.youtubeUrl(), message.lessonId());

            boolean subtitlesAvailable = subtitleUrl != null;
            List<DictationSentencePayload> sentences = subtitlesAvailable
                    ? buildSentences(audioUrl, subtitleUrl, message.lessonId())
                    : List.of();

            return DictationProcessingCompletedMessage.completed(
                    message.lessonId(),
                    message.userId(),
                    audioUrl,
                    thumbnailUrl,
                    subtitlesAvailable,
                    sentences
            );
        } catch (Exception e) {
            log.error("Xử lý media lesson {} thất bại", message.lessonId(), e);
            return DictationProcessingCompletedMessage.failed(
                    message.lessonId(),
                    message.userId(),
                    safeErrorMessage(e)
            );
        }
    }

    private List<DictationSentencePayload> buildSentences(
            String audioUrl,
            String subtitleUrl,
            Long lessonId) {
        List<SubtitleCue> cues = parseSubtitles(subtitleUrl);
        List<SentenceDraft> drafts = cuesToSentenceDrafts(cues);
        List<DictationSentencePayload> result = new ArrayList<>();

        for (SentenceDraft draft : drafts) {
            String sentenceAudio = null;
            if (audioUrl != null) {
                try {
                    sentenceAudio = splitSentence(
                            audioUrl,
                            draft.startTime(),
                            draft.endTime(),
                            lessonId,
                            draft.orderIndex()
                    );
                } catch (RuntimeException e) {
                    // Giữ nguyên behavior cũ: một câu lỗi không làm mất toàn bộ lesson.
                    log.warn("Cắt câu {} thất bại: {}", draft.orderIndex(), e.getMessage());
                }
            }
            result.add(new DictationSentencePayload(
                    draft.orderIndex(),
                    draft.startTime(),
                    draft.endTime(),
                    sentenceAudio,
                    draft.transcript()
            ));
        }
        return result;
    }

    private String downloadAudio(String youtubeUrl, Long lessonId) {
        Path lessonDir = lessonDirectory(lessonId);
        Path outputFile = lessonDir.resolve("full.mp3");

        runProcess(new ProcessBuilder(
                ytDlpPath,
                "-x",
                "--audio-format", "mp3",
                "--audio-quality", "5",
                "-o", outputFile.toString(),
                "--no-playlist",
                youtubeUrl
        ), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp download");

        if (!Files.exists(outputFile)) {
            throw new IllegalStateException("yt-dlp không tạo được file audio");
        }
        return "dictation/" + lessonId + "/full.mp3";
    }

    private String downloadThumbnail(String youtubeUrl, Long lessonId) {
        Path lessonDir = lessonDirectory(lessonId);
        Path outputFile = lessonDir.resolve("thumbnail.%(ext)s");

        try {
            runProcess(new ProcessBuilder(
                    ytDlpPath,
                    "--write-thumbnail",
                    "--skip-download",
                    "--convert-thumbnails", "jpg",
                    "-o", outputFile.toString(),
                    "--no-playlist",
                    youtubeUrl
            ), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp thumbnail");
        } catch (RuntimeException e) {
            log.warn("Thumbnail lesson {} không tải được, bỏ qua", lessonId);
            return null;
        }

        Path thumbFile = lessonDir.resolve("thumbnail.jpg");
        return Files.exists(thumbFile) ? "dictation/" + lessonId + "/thumbnail.jpg" : null;
    }

    private String downloadSubtitles(String youtubeUrl, Long lessonId) {
        Path lessonDir = lessonDirectory(lessonId);
        String regular = tryDownloadSubtitles(youtubeUrl, lessonDir, false);
        if (regular != null) {
            return regular;
        }
        return tryDownloadSubtitles(youtubeUrl, lessonDir, true);
    }

    private String tryDownloadSubtitles(String youtubeUrl, Path lessonDir, boolean autoGenerated) {
        List<String> args = new ArrayList<>();
        args.add(ytDlpPath);
        args.add("--write-subs");
        if (autoGenerated) {
            args.add("--write-auto-sub");
        }
        args.add("--sub-lang");
        args.add("en");
        args.add("--sub-format");
        args.add("vtt/srt/best");
        args.add("--skip-download");
        args.add("-o");
        args.add(lessonDir.resolve("subs.en.%(ext)s").toString());
        args.add("--no-playlist");
        args.add(youtubeUrl);

        try {
            runProcess(new ProcessBuilder(args), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp subtitles");
        } catch (RuntimeException e) {
            return null;
        }

        try (var paths = Files.newDirectoryStream(lessonDir, "subs.en.*")) {
            for (Path path : paths) {
                String name = path.getFileName().toString().toLowerCase();
                if (name.endsWith(".vtt") || name.endsWith(".srt")) {
                    return "dictation/" + lessonDir.getFileName() + "/" + path.getFileName();
                }
            }
        } catch (IOException e) {
            log.warn("Không đọc được thư mục subtitle lesson {}", lessonDir, e);
        }
        return null;
    }

    private String splitSentence(
            String fullAudioRelativePath,
            double startTime,
            double endTime,
            Long lessonId,
            int orderIndex) {
        Path fullAudioPath = uploadDir.getParent().resolve(fullAudioRelativePath).normalize();
        if (!Files.exists(fullAudioPath)) {
            throw new IllegalStateException("Không tìm thấy audio gốc " + fullAudioPath);
        }

        Path lessonDir = lessonDirectory(lessonId);
        String fileName = String.format("sentence-%02d.mp3", orderIndex);
        Path outputFile = lessonDir.resolve(fileName);

        runProcess(new ProcessBuilder(
                ffmpegPath,
                "-y",
                "-i", fullAudioPath.toString(),
                "-ss", String.valueOf(startTime),
                "-to", String.valueOf(endTime),
                "-c", "copy",
                outputFile.toString()
        ), SPLIT_TIMEOUT_SECONDS, "ffmpeg split");

        if (!Files.exists(outputFile)) {
            throw new IllegalStateException("ffmpeg không tạo được file câu");
        }
        return "dictation/" + lessonId + "/" + fileName;
    }

    private List<SubtitleCue> parseSubtitles(String relativePath) {
        Path fullPath = uploadDir.getParent().resolve(relativePath).normalize();
        if (!Files.exists(fullPath)) {
            throw new IllegalStateException("Không tìm thấy subtitle " + fullPath);
        }

        try {
            String content = Files.readString(fullPath, StandardCharsets.UTF_8);
            return relativePath.toLowerCase().endsWith(".vtt") || content.toLowerCase().startsWith("webvtt")
                    ? parseVtt(content)
                    : parseSrt(content);
        } catch (IOException e) {
            throw new IllegalStateException("Không đọc được subtitle", e);
        }
    }

    List<SubtitleCue> parseVtt(String content) {
        String[] lines = content.split("\\r?\\n");
        List<RawCue> rawCues = new ArrayList<>();
        boolean rolling = false;
        int i = 0;
        while (i < lines.length) {
            if (lines[i].contains("-->")) {
                Timing timing = parseTimingLine(lines[i].trim());
                i++;
                List<String> textLines = new ArrayList<>();
                while (i < lines.length && !lines[i].isEmpty()) {
                    if (INLINE_TIMESTAMP_PATTERN.matcher(lines[i]).find()) {
                        rolling = true;
                    }
                    textLines.add(lines[i]);
                    i++;
                }
                rawCues.add(new RawCue(timing.start(), timing.end(), textLines));
            }
            i++;
        }

        List<SubtitleCue> cues = new ArrayList<>();
        String previousText = null;
        for (RawCue rawCue : rawCues) {
            StringBuilder text = new StringBuilder();
            for (String raw : rawCue.textLines()) {
                if (rolling && !INLINE_TIMESTAMP_PATTERN.matcher(raw).find()) {
                    continue;
                }
                String cleaned = cleanText(raw);
                if (!cleaned.isBlank()) {
                    if (text.length() > 0) {
                        text.append(' ');
                    }
                    text.append(cleaned);
                }
            }
            String value = text.toString().trim();
            if (!value.isBlank() && !value.equals(previousText)) {
                cues.add(new SubtitleCue(rawCue.start(), rawCue.end(), value));
                previousText = value;
            }
        }
        return cues;
    }

    List<SubtitleCue> parseSrt(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        for (String block : content.split("\\r?\\n\\r?\\n")) {
            String[] lines = block.split("\\r?\\n");
            if (lines.length < 2) {
                continue;
            }
            String timingLine = lines[0].trim().matches("\\d+") && lines.length > 1 ? lines[1] : lines[0];
            int textStart = lines[0].trim().matches("\\d+") ? 2 : 1;
            if (!timingLine.contains("-->")) {
                continue;
            }

            Timing timing = parseTimingLine(timingLine);
            StringBuilder text = new StringBuilder();
            for (int i = textStart; i < lines.length; i++) {
                String cleaned = cleanText(lines[i]);
                if (!cleaned.isBlank()) {
                    if (text.length() > 0) {
                        text.append(' ');
                    }
                    text.append(cleaned);
                }
            }
            if (text.length() > 0) {
                cues.add(new SubtitleCue(timing.start(), timing.end(), text.toString().trim()));
            }
        }
        return cues;
    }

    List<SentenceDraft> cuesToSentenceDrafts(List<SubtitleCue> cues) {
        List<SentenceDraft> sentences = new ArrayList<>();
        if (cues == null || cues.isEmpty()) {
            return sentences;
        }

        StringBuilder buffer = new StringBuilder();
        double segmentStart = -1;
        double lastEnd = 0;
        int words = 0;
        String enders = ".!?。！？…";

        for (SubtitleCue cue : cues) {
            String text = cleanText(cue.text());
            if (text.isBlank()) {
                lastEnd = cue.endTime();
                continue;
            }
            if (segmentStart < 0) {
                segmentStart = cue.startTime();
            }
            if (buffer.length() > 0) {
                buffer.append(' ');
            }
            buffer.append(text);
            words += text.split("\\s+").length;
            lastEnd = cue.endTime();

            char last = text.charAt(text.length() - 1);
            if (enders.indexOf(last) >= 0 || words >= 12) {
                addDraft(sentences, buffer, segmentStart, lastEnd);
                buffer.setLength(0);
                words = 0;
                segmentStart = -1;
            }
        }

        if (buffer.length() > 0) {
            addDraft(sentences, buffer, segmentStart >= 0 ? segmentStart : lastEnd - Math.min(3, lastEnd), lastEnd);
        }
        return sentences;
    }

    private void addDraft(List<SentenceDraft> result, StringBuilder buffer, double start, double end) {
        String transcript = normalizeTranscript(buffer.toString());
        if (!transcript.isBlank()) {
            result.add(new SentenceDraft(result.size() + 1, start, end, transcript));
        }
    }

    private Timing parseTimingLine(String line) {
        String[] parts = line.split("-->");
        if (parts.length < 2) {
            return new Timing(0, 0);
        }
        return new Timing(parseTimeToSeconds(firstToken(parts[0])), parseTimeToSeconds(firstToken(parts[1])));
    }

    private double parseTimeToSeconds(String value) {
        String[] hms = value.trim().replace(',', '.').split(":");
        try {
            if (hms.length == 3) {
                return Integer.parseInt(hms[0]) * 3600
                        + Integer.parseInt(hms[1]) * 60
                        + Double.parseDouble(hms[2]);
            }
            if (hms.length == 2) {
                return Integer.parseInt(hms[0]) * 60 + Double.parseDouble(hms[1]);
            }
        } catch (NumberFormatException ignored) {
            // Trả 0 như parser cũ; cue lỗi sẽ được loại khỏi kết quả hợp lệ ở bước kiểm thử.
        }
        return 0;
    }

    private String cleanText(String text) {
        if (text == null) {
            return "";
        }
        String cleaned = decodeHtmlEntities(text);
        cleaned = HTML_TAG_PATTERN.matcher(cleaned).replaceAll("");
        cleaned = LEADING_CAPTION_MARKER_PATTERN.matcher(cleaned).replaceAll("");
        return WHITESPACE_PATTERN.matcher(cleaned).replaceAll(" ").trim();
    }

    private String decodeHtmlEntities(String text) {
        String decoded = text;
        for (int i = 0; i < 3; i++) {
            String next = decoded
                    .replaceAll("(?i)&nbsp(?:;|\\b)", " ")
                    .replaceAll("(?i)&amp(?:;|\\b)", "&")
                    .replaceAll("(?i)&lt(?:;|\\b)", "<")
                    .replaceAll("(?i)&gt(?:;|\\b)", ">")
                    .replaceAll("(?i)&quot(?:;|\\b)", "\"")
                    .replaceAll("(?i)&apos(?:;|\\b)", "'")
                    .replace("&#39;", "'");

            Matcher matcher = NUMERIC_ENTITY_PATTERN.matcher(next);
            StringBuffer result = new StringBuffer();
            while (matcher.find()) {
                try {
                    String raw = matcher.group(1);
                    int codePoint = raw.startsWith("x") || raw.startsWith("X")
                            ? Integer.parseInt(raw.substring(1), 16)
                            : Integer.parseInt(raw);
                    matcher.appendReplacement(result,
                            Matcher.quoteReplacement(new String(Character.toChars(codePoint))));
                } catch (IllegalArgumentException ex) {
                    matcher.appendReplacement(result, Matcher.quoteReplacement(matcher.group(0)));
                }
            }
            matcher.appendTail(result);
            decoded = result.toString();
            if (decoded.equals(text)) {
                break;
            }
            text = decoded;
        }
        return decoded;
    }

    private String normalizeTranscript(String text) {
        return text == null ? "" : text.replaceAll("\\s+", " ").trim();
    }

    private String firstToken(String value) {
        String trimmed = value.trim();
        int space = trimmed.indexOf(' ');
        return space >= 0 ? trimmed.substring(0, space) : trimmed;
    }

    private Path lessonDirectory(Long lessonId) {
        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId)).normalize();
        if (!lessonDir.startsWith(uploadDir)) {
            throw new IllegalArgumentException("lessonId không hợp lệ");
        }
        try {
            Files.createDirectories(lessonDir);
        } catch (IOException e) {
            throw new IllegalStateException("Không thể tạo thư mục lesson", e);
        }
        return lessonDir;
    }

    private void validateYoutubeUrl(String url) {
        if (url == null || !YOUTUBE_URL_PATTERN.matcher(url).matches()) {
            throw new IllegalArgumentException("URL YouTube không hợp lệ");
        }
    }

    private void runProcess(ProcessBuilder processBuilder, long timeoutSeconds, String taskName) {
        processBuilder.redirectErrorStream(true);
        try {
            Process process = processBuilder.start();
            Future<String> output = processOutputExecutor.submit(() -> {
                StringBuilder text = new StringBuilder();
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        text.append(line).append('\n');
                    }
                }
                return text.toString();
            });

            if (!process.waitFor(timeoutSeconds, TimeUnit.SECONDS)) {
                process.destroyForcibly();
                output.cancel(true);
                throw new IllegalStateException(taskName + " timeout");
            }

            String logs = output.get(5, TimeUnit.SECONDS);
            if (process.exitValue() != 0) {
                log.error("{} exit {}: {}", taskName, process.exitValue(), logs);
                throw new IllegalStateException(taskName + " thất bại");
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException(taskName + " bị interrupt", e);
        } catch (IOException | ExecutionException | TimeoutException e) {
            throw new IllegalStateException(taskName + " không chạy được", e);
        }
    }

    private String safeErrorMessage(Exception e) {
        String message = e.getMessage();
        if (message == null || message.isBlank()) {
            return e.getClass().getSimpleName();
        }
        return message.length() > 500 ? message.substring(0, 500) : message;
    }

    private record RawCue(double start, double end, List<String> textLines) {
    }

    private record Timing(double start, double end) {
    }

    record SubtitleCue(double startTime, double endTime, String text) {
    }

    record SentenceDraft(int orderIndex, double startTime, double endTime, String transcript) {
    }
}
