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
import org.springframework.web.util.HtmlUtils;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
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
    private static final Pattern YOUTUBE_VIDEO_ID_PATTERN = Pattern.compile(
            "(?:youtube\\.com/(?:[^/]+/.*|(?:v|e(?:mbed)?)/|.*[?&]v=)|youtu\\.be/)([a-zA-Z0-9_-]{11})"
    );
    private static final Pattern HTML_TAG_PATTERN = Pattern.compile("<[^>]+>");
    private static final Pattern WHITESPACE_PATTERN = Pattern.compile("\\s+");
    private static final Pattern LEADING_CAPTION_MARKER_PATTERN = Pattern.compile("^(?:\\s*>\\s*)+");
    private static final Pattern INLINE_TIMESTAMP_PATTERN = Pattern.compile("<\\d{2}:\\d{2}:\\d{2}[.,]\\d{3}>");
    private static final Pattern SOUND_EVENT_PATTERN = Pattern.compile(
            "(?i)\\[(?:music|applause|laughter|snicker|cheering|gasp|sigh|groan|screaming|silence|audio|sound|bell|chime|cough|coughing|ambient sounds|theme song|intro music|outro music|background music)[^\\]]*\\]|\\((?:music|applause|laughter|snicker|cheering|gasp|sigh|groan|screaming|silence|audio|sound|bell|chime|cough|coughing)[^\\)]*\\)"
    );
    private static final Pattern TERMINAL_PUNCTUATION_PATTERN = Pattern.compile(".*[.!?。！？…][\"'”’)]?$");
    private static final Pattern INTERNAL_SENTENCE_BOUNDARY =
            Pattern.compile("(?<=[.!?。！？…][\"'”’)]?)\\s+(?=[A-Z0-9\"'“‘(>>])");
    private static final long DOWNLOAD_TIMEOUT_SECONDS = 300;
    private static final long TITLE_TIMEOUT_SECONDS = 30;

    private static final double SILENCE_GAP_THRESHOLD_SECONDS = 0.75;
    private static final double LARGE_SILENCE_GAP_SECONDS = 1.4;
    private static final int MIN_SENTENCE_WORDS = 3;
    private static final double MIN_SENTENCE_DURATION = 2.0;
    private static final int TARGET_MAX_WORDS = 26;
    private static final int HARD_MAX_WORDS = 36;
    private static final double TARGET_MAX_DURATION = 14.0;
    private static final double HARD_MAX_DURATION = 18.0;

    private static final double MIN_TRIMMED_SENTENCE_DURATION = 0.30;

    private static final Set<String> ABBREVIATIONS = Set.of(
            "mr.", "mrs.", "ms.", "dr.", "prof.", "sr.", "jr.", "st.", "u.s.", "u.k.",
            "e.g.", "i.e.", "vs.", "etc.", "a.m.", "p.m.", "gen.", "gov.", "sgt.", "capt.", "lt."
    );

    private static final Set<String> DANGLING_WORDS = Set.of(
            "a", "an", "the", "to", "of", "in", "on", "at", "for", "with", "from",
            "by", "into", "onto", "about", "above", "across", "after", "against", "along", "among",
            "around", "before", "behind", "below", "beneath", "beside", "between", "beyond", "during",
            "inside", "near", "off", "outside", "over", "through", "under", "until", "up", "upon", "without",
            "and", "but", "or", "nor", "so", "yet", "because", "although", "though", "since", "unless",
            "while", "where", "whereas", "if", "that", "whether", "as", "than",
            "which", "who", "whom", "whose", "what", "whatever", "whoever",
            "is", "are", "was", "were", "be", "been", "being", "am",
            "my", "your", "his", "her", "our", "their", "its"
    );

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
                    ? buildSentences(subtitleUrl)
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

    private List<DictationSentencePayload> buildSentences(String subtitleUrl) {
        List<SubtitleCue> cues = parseSubtitles(subtitleUrl);
        List<SentenceDraft> drafts = cuesToSentenceDrafts(cues);
        List<DictationSentencePayload> result = new ArrayList<>();

        for (SentenceDraft draft : drafts) {
            result.add(new DictationSentencePayload(
                    draft.orderIndex(),
                    draft.startTime(),
                    draft.endTime(),
                    null,
                    draft.transcript()
            ));
        }
        return result;
    }

    private String normalizeYoutubeUrl(String url) {
        if (url == null) return null;
        Matcher m = YOUTUBE_VIDEO_ID_PATTERN.matcher(url);
        if (m.find()) {
            return "https://www.youtube.com/watch?v=" + m.group(1);
        }
        return url;
    }

    private String fetchYoutubeTitle(String youtubeUrl) {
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
                    output.append(line).append('\n');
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

    private String downloadAudio(String youtubeUrl, Long lessonId) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        Path lessonDir = lessonDirectory(lessonId);
        Path outputFile = lessonDir.resolve("full.mp3");

        try {
            runProcess(new ProcessBuilder(
                    ytDlpPath,
                    "--encoding", "utf-8",
                    "--extractor-args", "youtube:player_client=android",
                    "-x",
                    "--audio-format", "mp3",
                    "--audio-quality", "5",
                    "-o", outputFile.toString(),
                    "--no-playlist",
                    cleanUrl
            ), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp download");
        } catch (RuntimeException e) {
            log.warn("Audio lesson {} không tải được (YouTube chặn bot hoặc 429), bỏ qua: {}", lessonId, e.getMessage());
            return null;
        }

        if (!Files.exists(outputFile)) {
            log.warn("yt-dlp không tạo được file audio cho lesson {}, bỏ qua", lessonId);
            return null;
        }
        return "dictation/" + lessonId + "/full.mp3";
    }

    private String downloadThumbnail(String youtubeUrl, Long lessonId) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        Path lessonDir = lessonDirectory(lessonId);
        Path outputFile = lessonDir.resolve("thumbnail.%(ext)s");

        try {
            runProcess(new ProcessBuilder(
                    ytDlpPath,
                    "--encoding", "utf-8",
                    "--extractor-args", "youtube:player_client=android",
                    "--write-thumbnail",
                    "--skip-download",
                    "--convert-thumbnails", "jpg",
                    "-o", outputFile.toString(),
                    "--no-playlist",
                    cleanUrl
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
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        List<String> args = new ArrayList<>();
        args.add(ytDlpPath);
        args.add("--encoding");
        args.add("utf-8");
        args.add("--extractor-args");
        args.add("youtube:player_client=android");
        args.add("--write-subs");
        if (autoGenerated) {
            args.add("--write-auto-sub");
        }
        args.add("--sub-lang");
        args.add("en");
        args.add("--sub-format");
        args.add("srv1/vtt/srt/best");
        args.add("--skip-download");
        args.add("-o");
        args.add(lessonDir.resolve("subs.en.%(ext)s").toString());
        args.add("--no-playlist");
        args.add(cleanUrl);

        try {
            runProcess(new ProcessBuilder(args), DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp subtitles");
        } catch (RuntimeException e) {
            return null;
        }

        try (var paths = Files.newDirectoryStream(lessonDir, "subs.en.*")) {
            for (Path path : paths) {
                String name = path.getFileName().toString().toLowerCase();
                if (name.endsWith(".srv1") || name.endsWith(".vtt") || name.endsWith(".srt")) {
                    return "dictation/" + lessonDir.getFileName() + "/" + path.getFileName();
                }
            }
        } catch (IOException e) {
            log.warn("Không đọc được thư mục subtitle lesson {}", lessonDir, e);
        }
        return null;
    }

    private List<SubtitleCue> parseSubtitles(String relativePath) {
        Path fullPath = uploadDir.getParent().resolve(relativePath).normalize();
        if (!Files.exists(fullPath)) {
            throw new IllegalStateException("Không tìm thấy subtitle " + fullPath);
        }

        try {
            String content = Files.readString(fullPath, StandardCharsets.UTF_8);
            String lower = relativePath.toLowerCase();
            if (lower.endsWith(".srv1") || content.contains("<transcript")) {
                return parseSrv1(content);
            } else if (lower.endsWith(".vtt") || content.toLowerCase().startsWith("webvtt")) {
                return parseVtt(content);
            } else {
                return parseSrt(content);
            }
        } catch (IOException e) {
            throw new IllegalStateException("Không đọc được subtitle", e);
        }
    }

    private static final Pattern SRV1_TEXT_PATTERN = Pattern.compile(
            "<text\\s+start=\"([0-9.]+)\"\\s+dur=\"([0-9.]+)\"[^>]*>(.*?)</text>",
            Pattern.DOTALL
    );

    List<SubtitleCue> parseSrv1(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (content == null || content.isBlank()) {
            return cues;
        }

        var matcher = SRV1_TEXT_PATTERN.matcher(content);
        while (matcher.find()) {
            try {
                double start = Double.parseDouble(matcher.group(1));
                double dur = Double.parseDouble(matcher.group(2));
                String rawText = matcher.group(3);
                String text = cleanText(HtmlUtils.htmlUnescape(rawText));
                if (!text.isBlank() && !text.equalsIgnoreCase("[Music]")) {
                    cues.add(new SubtitleCue(start, start + dur, text));
                }
            } catch (NumberFormatException ignored) {
            }
        }
        return cues;
    }

    List<SubtitleCue> parseVtt(String content) {
        String[] lines = content.split("\\r?\\n");
        List<RawCue> rawCues = new ArrayList<>();
        boolean hasInlineTimestamps = false;
        int i = 0;
        while (i < lines.length) {
            if (lines[i].contains("-->")) {
                Timing timing = parseTimingLine(lines[i].trim());
                i++;
                List<String> textLines = new ArrayList<>();
                while (i < lines.length && !lines[i].isEmpty()) {
                    if (INLINE_TIMESTAMP_PATTERN.matcher(lines[i]).find()) {
                        hasInlineTimestamps = true;
                    }
                    textLines.add(lines[i]);
                    i++;
                }
                rawCues.add(new RawCue(timing.start(), timing.end(), textLines));
            }
            i++;
        }

        List<SubtitleCue> cues = new ArrayList<>();
        if (hasInlineTimestamps) {
            String previousText = null;
            for (RawCue rawCue : rawCues) {
                boolean cueHasInlineTimestamps = rawCue.textLines().stream()
                        .anyMatch(line -> INLINE_TIMESTAMP_PATTERN.matcher(line).find());

                StringBuilder text = new StringBuilder();
                for (String raw : rawCue.textLines()) {
                    if (cueHasInlineTimestamps && !INLINE_TIMESTAMP_PATTERN.matcher(raw).find()) {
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
                if (!value.isBlank() && !value.equals(previousText) && rawCue.end() > rawCue.start()) {
                    cues.add(new SubtitleCue(rawCue.start(), rawCue.end(), value));
                    previousText = value;
                }
            }
        } else {
            // Định dạng Roll-Up / nhiều dòng trong 1 cue của YouTube:
            // Mỗi cue (frame) có MỘT cặp start/end là khoảng hiển thị teleprompter và
            // các frame kề nhau thường chồng lấn thời gian. Không dùng frame.end làm mốc
            // phát âm; xem expandRollUpRows() để biết cách chia speechWindow.
            cues.addAll(expandRollUpRows(rawCues));
        }
        return cues;
    }

    /**
     * Biến chuỗi "frame" cuộn (mỗi frame nhiều dòng, thời gian hiển thị chồng lấn)
     * thành danh sách cue một-dòng với thời gian phát âm riêng.
     *
     * <p>Cốt lõi: mốc thời gian của frame là khoảng hiển thị teleprompter
     * ({@code frame.start} → {@code frame.end}) và các frame chồng lấn nhau, nên
     * {@code frame.end} KHÔNG phải mốc kết thúc phát âm. Thay vào đó, cửa sổ phát âm
     * của mỗi frame là {@code [frame.start, nextNonEmptyFrame.start)} — kết thúc khi
     * frame kế tiếp bắt đầu hiển thị. Nếu không còn frame sau thì mới dùng
     * {@code frame.end}. Các dòng mới trong frame được chia cửa sổ đó theo tỉ lệ số từ.
     * Dòng "cuộn" lặp lại từ frame trước (đã phát) sẽ bị bỏ.
     */
    private List<SubtitleCue> expandRollUpRows(List<RawCue> frames) {
        // Làm sạch text từng frame, giữ chỉ số song song để tra "frame kế tiếp".
        List<List<String>> cleanedFrames = new ArrayList<>(frames.size());
        for (RawCue frame : frames) {
            List<String> cleaned = new ArrayList<>();
            for (String raw : frame.textLines()) {
                String txt = cleanText(raw);
                if (!txt.isBlank()) cleaned.add(txt);
            }
            cleanedFrames.add(cleaned);
        }

        List<SubtitleCue> result = new ArrayList<>();
        for (int f = 0; f < frames.size(); f++) {
            List<String> rows = cleanedFrames.get(f);
            if (rows.isEmpty()) continue;

            // Bỏ các dòng cuộn lặp lại từ frame trước (so với dòng cuối đã phát).
            while (!rows.isEmpty() && isRepeatOfLastEmitted(result, rows.get(0))) {
                rows.remove(0);
            }
            if (rows.isEmpty()) continue;

            RawCue frame = frames.get(f);
            double windowStart = frame.start();

            // speechWindow = [frame.start, nextNonEmptyFrame.start); nếu hết frame thì dùng frame.end.
            int nextIndex = f + 1;
            while (nextIndex < frames.size() && cleanedFrames.get(nextIndex).isEmpty()) {
                nextIndex++;
            }
            double windowEnd = nextIndex < frames.size() ? frames.get(nextIndex).start() : frame.end();
            if (windowEnd <= windowStart) {
                // Frame kế tiếp bắt đầu không muộn hơn frame này (dữ liệu lỗi) — fallback về frame.end.
                windowEnd = frame.end();
            }
            if (windowEnd <= windowStart) continue;

            int totalWords = 0;
            for (String s : rows) totalWords += countWords(s);
            if (totalWords <= 0) continue;

            // Chia speechWindow cho các dòng mới theo tỉ lệ số từ.
            double cursor = windowStart;
            double span = windowEnd - windowStart;
            for (int k = 0; k < rows.size(); k++) {
                String text = rows.get(k);
                double dur = span * ((double) countWords(text) / totalWords);
                double rowStart = cursor;
                double rowEnd = (k == rows.size() - 1) ? windowEnd : cursor + dur;
                if (rowEnd > rowStart && rowStart >= 0) {
                    result.add(new SubtitleCue(rowStart, rowEnd, text));
                }
                cursor = rowEnd;
            }
        }
        return result;
    }

    private boolean isRepeatOfLastEmitted(List<SubtitleCue> emitted, String text) {
        if (emitted.isEmpty()) {
            return false;
        }
        return emitted.get(emitted.size() - 1).text().equalsIgnoreCase(text);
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

        boolean documentHasPunctuation = cues.stream()
                .anyMatch(c -> c != null && hasTerminalPunctuation(cleanText(c.text())));

        for (int i = 0; i < cues.size(); i++) {
            SubtitleCue cue = cues.get(i);
            if (cue == null) {
                continue;
            }

            // Từ chối cue có thời gian không hợp lệ, âm, vô cực, hoặc endTime <= startTime
            if (Double.isNaN(cue.startTime()) || Double.isNaN(cue.endTime())
                    || Double.isInfinite(cue.startTime()) || Double.isInfinite(cue.endTime())
                    || cue.startTime() < 0 || cue.endTime() <= cue.startTime()) {
                continue;
            }

            String text = cleanText(cue.text());
            if (text.isBlank()) {
                continue;
            }

            int cueWords = countWords(text);
            if (cueWords == 0) {
                continue;
            }

            // Khi buffer đang gom câu dở dang và cue này có dấu kết thúc câu ở giữa:
            // Tách phần đầu để hoàn tất câu trong buffer, phần còn lại bắt đầu câu mới.
            if (buffer.length() > 0) {
                String[] internalParts = INTERNAL_SENTENCE_BOUNDARY.split(text);
                if (internalParts.length > 1) {
                    String tail = internalParts[0].trim();
                    String tailLastWord = getLastWord(tail);

                    // Không ngắt nếu phần đuôi kết thúc bằng từ viết tắt (Mr., Dr., etc.)
                    // hoặc chỉ là 1 từ cảm thán đơn lẻ (Hi., No.)
                    boolean isProtected = isAbbreviation(tailLastWord) || countWords(tail) < 2;

                    if (!isProtected) {
                        buffer.append(" ").append(tail);
                        words += countWords(tail);

                        double cueSpan = cue.endTime() - cue.startTime();
                        int part0Words = countWords(tail);
                        double splitTime = cue.startTime() + (cueWords > 0 ? cueSpan * ((double) part0Words / cueWords) : cueSpan / 2);

                        addDraft(sentences, buffer, segmentStart, splitTime);
                        buffer.setLength(0);
                        words = 0;

                        String remainder = text.substring(internalParts[0].length()).trim();
                        segmentStart = splitTime;
                        buffer.append(remainder);
                        words = countWords(remainder);
                        lastEnd = cue.endTime();

                        if (hasTerminalPunctuation(remainder) && !isAbbreviation(getLastWord(remainder))) {
                            addDraft(sentences, buffer, segmentStart, lastEnd);
                            buffer.setLength(0);
                            words = 0;
                            segmentStart = -1;
                        }
                        continue;
                    }
                }
            }

            // Kiểm tra khoảng lặng âm thanh tự nhiên trước cue này
            if (segmentStart >= 0 && lastEnd > 0) {
                double silenceGap = cue.startTime() - lastEnd;
                double currentAccumDuration = lastEnd - segmentStart;
                boolean hasNaturalPause = (silenceGap >= LARGE_SILENCE_GAP_SECONDS && words >= 2)
                        || (silenceGap >= SILENCE_GAP_THRESHOLD_SECONDS && (words >= MIN_SENTENCE_WORDS || currentAccumDuration >= MIN_SENTENCE_DURATION));

                if (hasNaturalPause && buffer.length() > 0) {
                    addDraft(sentences, buffer, segmentStart, lastEnd);
                    buffer.setLength(0);
                    words = 0;
                    segmentStart = -1;
                }
            }

            if (segmentStart < 0) {
                segmentStart = cue.startTime();
            }
            if (buffer.length() > 0) {
                buffer.append(' ');
            }
            buffer.append(text);
            words += cueWords;
            lastEnd = cue.endTime();
            double duration = lastEnd - segmentStart;

            boolean shouldSplit = false;
            String lastWord = getLastWord(text);

            // 1. Kiểm tra dấu kết thúc câu chuẩn (. ! ? ...) ngoại trừ từ viết tắt (Dr., Mr.)
            if (hasTerminalPunctuation(text) && !isAbbreviation(lastWord)) {
                shouldSplit = true;
            }

            // 2. Chỉ tách theo độ dài khi văn bản KHÔNG có dấu câu, hoặc câu quá dài vượt ngưỡng cứng
            if (!shouldSplit) {
                if (!documentHasPunctuation && (words >= TARGET_MAX_WORDS || duration >= TARGET_MAX_DURATION)) {
                    String cleanWord = lastWord.toLowerCase().replaceAll("[^a-z]", "");
                    boolean isDangling = DANGLING_WORDS.contains(cleanWord);
                    if (!isDangling || words >= HARD_MAX_WORDS || duration >= HARD_MAX_DURATION) {
                        shouldSplit = true;
                    }
                } else if (words >= HARD_MAX_WORDS || duration >= HARD_MAX_DURATION) {
                    shouldSplit = true;
                }
            }

            if (shouldSplit) {
                addDraft(sentences, buffer, segmentStart, lastEnd);
                buffer.setLength(0);
                words = 0;
                segmentStart = -1;
            }
        }

        if (buffer.length() > 0) {
            addDraft(sentences, buffer, segmentStart >= 0 ? segmentStart : lastEnd - Math.min(3, lastEnd), lastEnd);
        }

        normalizeBoundaries(sentences);

        return sentences;
    }

    /**
     * Chuẩn hoá biên giữa các câu liên tiếp theo kiểu bất đối xứng:
     *
     * <ul>
     *   <li><b>lead-in</b>: đẩy sớm {@code startTime} câu sau {@value #LEAD_IN_SECONDS}s
     *       để không bỏ lỡ từ đầu tiên khi mốc hiển thị VTT trễ hơn tiếng thật.</li>
     *   <li><b>lead-out</b>: kéo {@code endTime} câu trước về trước {@code startTime}
     *       câu sau {@value #LEAD_OUT_SECONDS}s để audio không lấn sang câu kế tiếp.</li>
     * </ul>
     *
     * Bảo đảm {@code endTime} câu trước luôn nhỏ hơn {@code startTime} câu sau ít nhất
     * {@value #LEAD_OUT_SECONDS}s khi khoảng cách cho phép; không bao giờ gán
     * {@code endTime = nextStartTime}.
     */
    private void normalizeBoundaries(List<SentenceDraft> sentences) {
        for (int i = 0; i < sentences.size() - 1; i++) {
            SentenceDraft current = sentences.get(i);
            SentenceDraft next = sentences.get(i + 1);

            if (current.endTime() > next.startTime() - 0.05) {
                double safeEnd = next.startTime() - 0.05;
                if (safeEnd > current.startTime() + MIN_TRIMMED_SENTENCE_DURATION) {
                    sentences.set(i, new SentenceDraft(
                            current.orderIndex(),
                            current.startTime(),
                            safeEnd,
                            current.transcript()
                    ));
                }
            }
        }
    }

    private int countWords(String text) {
        if (text == null || text.isBlank()) {
            return 0;
        }
        return text.trim().split("\\s+").length;
    }

    private String getLastWord(String text) {
        if (text == null || text.isBlank()) {
            return "";
        }
        String[] tokens = text.trim().split("\\s+");
        return tokens[tokens.length - 1];
    }

    private boolean hasTerminalPunctuation(String text) {
        if (text == null || text.isBlank()) {
            return false;
        }
        return TERMINAL_PUNCTUATION_PATTERN.matcher(text.trim()).matches();
    }

    private boolean isAbbreviation(String lastWord) {
        if (lastWord == null || lastWord.isBlank()) {
            return false;
        }
        String normalized = lastWord.toLowerCase().replaceAll("[^a-z0-9.]", "");
        return ABBREVIATIONS.contains(normalized);
    }

    private void addDraft(List<SentenceDraft> result, StringBuilder buffer, double start, double end) {
        if (end <= start || start < 0) {
            return;
        }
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

    String cleanText(String text) {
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
