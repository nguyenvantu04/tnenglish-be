package com.example.tnenglish.service.impl;

import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.service.interfaces.AudioProcessingService;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.util.HtmlUtils;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.concurrent.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import com.example.tnenglish.dto.request.DictationSentenceRequest;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

@Service
@Slf4j
public class AudioProcessingImplement implements AudioProcessingService {

    private static final String GROQ_TRANSCRIPTION_URL = "https://api.groq.com/openai/v1/audio/transcriptions";
    private static final String DEFAULT_GROQ_MODEL = "whisper-large-v3-turbo";
    private static final long GROQ_TIMEOUT_SECONDS = 180;
    private static final double GROQ_MAX_NO_SPEECH_PROB = 0.6;
    private static final double GROQ_MIN_AVG_LOGPROB = -1.0;
    private static final int GROQ_ERROR_BODY_MAX_CHARS = 300;

    private final Path uploadDir;
    private final String ytDlpPath;
    private final String ffmpegPath;
    private final String groqApiKey;
    private final String groqModel;
    private final ExecutorService executor = Executors.newCachedThreadPool();
    private final HttpClient groqHttpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(10))
            .build();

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
    // Dấu đổi người nói của YouTube auto-caption: ">>" (có thể nằm GIỮA cue sau khi nối
    // nhiều dòng), đôi khi là "»". Học sinh chép chính tả không bao giờ gõ ký tự này nên
    // phải lọc sạch khỏi transcript, đồng thời coi đây là ranh giới câu BẮT BUỘC.
    private static final Pattern SPEAKER_CHANGE_PATTERN = Pattern.compile("\\s*(?:>{2,}|\\u00bb)\\s*");
    private static final long DOWNLOAD_TIMEOUT_SECONDS = 300;
    private static final long TITLE_TIMEOUT_SECONDS = 30;

    private static final ObjectMapper OBJECT_MAPPER = new ObjectMapper();

    // Cue cuối cùng không có cue nào chặn phía sau: chặn endTime bằng ngưỡng hợp lý để
    // không kéo dài vào đoạn nhạc nền/outro.
    private static final double MAX_TRAILING_CUE_DURATION_SECONDS = 12.0;
    private static final double MIN_CUE_DURATION_SECONDS = 0.05;

    // Tốc độ nói tiếng Anh thực tế ~0.35–0.45s/từ; dùng để ước lượng thời lượng nói và
    // không cho câu "tràn" vào khoảng lặng/nhạc outro khi YouTube kéo dài dDurationMs.
    private static final double SPEECH_RATE_SECONDS_PER_WORD = 0.40;
    private static final double TRAILING_SPEECH_TOLERANCE_SECONDS = 1.0;

    private static final double SILENCE_GAP_THRESHOLD_SECONDS = 0.75;
    private static final double LARGE_SILENCE_GAP_SECONDS = 1.4;
    private static final int MIN_SENTENCE_WORDS = 3;
    private static final double MIN_SENTENCE_DURATION = 2.0;
    private static final int TARGET_MAX_WORDS = 26;
    private static final int HARD_MAX_WORDS = 36;
    private static final double TARGET_MAX_DURATION = 14.0;
    private static final double HARD_MAX_DURATION = 18.0;

    // Khoảng cách an toàn tối thiểu giữa 2 câu để tránh chồng lấn âm thanh
    private static final double MIN_TRIMMED_SENTENCE_DURATION = 0.30;

    // Biên an toàn (lead-out) khi chuẩn hoá ranh giới giữa 2 câu: endTime câu trước phải
    // nhỏ hơn startTime câu sau ít nhất ngần này, tạo khoảng lặng tự nhiên để audio không
    // lấn sang từ đầu tiên của câu kế tiếp (bù cho độ trễ pauseVideo() phía player).
    private static final double SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS = 0.15;

    // Khoảng đệm tối thiểu giữa 2 lượt nói của 2 người khác nhau trong cùng một cue,
    // để câu người trước không dính sát vào câu người sau.
    private static final double SPEAKER_CHANGE_GAP_SECONDS = 0.15;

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

    public AudioProcessingImplement(
            @Value("${app.dictation.upload-dir:./uploads/dictation}") String uploadDir,
            @Value("${app.dictation.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.dictation.ffmpeg-path:ffmpeg}") String ffmpegPath,
            @Value("${app.dictation.groq-api-key:}") String groqApiKey,
            @Value("${app.dictation.groq-model:whisper-large-v3-turbo}") String groqModel) {
        this.uploadDir = Paths.get(uploadDir).toAbsolutePath().normalize();
        this.ytDlpPath = ytDlpPath;
        this.ffmpegPath = ffmpegPath;
        this.groqApiKey = groqApiKey;
        this.groqModel = (groqModel == null || groqModel.isBlank()) ? DEFAULT_GROQ_MODEL : groqModel;
    }

    @PostConstruct
    void init() {
        try {
            Files.createDirectories(uploadDir);
        } catch (IOException e) {
            throw new RuntimeException("Không thể tạo thư mục dictation: " + uploadDir, e);
        }
    }

    private String normalizeYoutubeUrl(String url) {
        if (url == null) return null;
        Matcher m = YOUTUBE_VIDEO_ID_PATTERN.matcher(url);
        if (m.find()) {
            return "https://www.youtube.com/watch?v=" + m.group(1);
        }
        return url;
    }

    @Override
    public String downloadAudio(String youtubeUrl, Long lessonId) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        validateYoutubeUrl(cleanUrl);

        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId));
        createDirectory(lessonDir);

        Path outputFile = lessonDir.resolve("full.mp3");

        ProcessBuilder pb = new ProcessBuilder(
                ytDlpPath,
                "--extractor-args", "youtube:player_client=android",
                "-x",
                "--audio-format", "mp3",
                "--audio-quality", "5",
                "-o", outputFile.toString(),
                "--no-playlist",
                cleanUrl
        );
        pb.redirectErrorStream(true);

        try {
            runProcess(pb, DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp download", ErrorCode.DICTATION_DOWNLOAD_FAILED);
        } catch (AppException e) {
            log.warn("Audio không tải được (YouTube chặn bot hoặc 429), bỏ qua audio cục bộ: {}", e.getMessage());
            return null;
        }

        if (!Files.exists(outputFile)) {
            log.warn("Audio không tạo được, bỏ qua audio cục bộ");
            return null;
        }

        log.info("Tải audio thành công: {}", outputFile);
        return "dictation/" + lessonId + "/full.mp3";
    }

    /**
     * Transcribe file audio bằng Groq Cloud Whisper ({@code whisper-large-v3-turbo}).
     *
     * <p>Nếu API key chưa cấu hình, file không tồn tại, hoặc gọi Groq gặp bất kỳ lỗi nào
     * (network, timeout, 401, quota...) thì trả về {@code null} để caller an toàn fallback
     * sang pipeline tải phụ đề YouTube hiện tại.
     */
    @Override
    public List<SubtitleCue> transcribeWithGroq(Path audioFile) {
        if (groqApiKey == null || groqApiKey.isBlank()) {
            log.info("Groq API key chưa cấu hình, bỏ qua Groq Whisper và dùng phụ đề YouTube");
            return null;
        }
        if (audioFile == null || !Files.isRegularFile(audioFile)) {
            log.warn("Không tìm thấy file audio để transcribe bằng Groq: {}", audioFile);
            return null;
        }

        try {
            String responseJson = sendGroqRequest(audioFile);
            List<SubtitleCue> cues = parseGroqResponse(responseJson);
            if (cues.isEmpty()) {
                log.warn("Groq Whisper không trả về câu hợp lệ cho {}", audioFile.getFileName());
                return null;
            }
            log.info("Groq Whisper tạo {} câu từ {}", cues.size(), audioFile.getFileName());
            return cues;
        } catch (Exception e) {
            log.warn("Groq Whisper thất bại ({}), fallback sang phụ đề YouTube", e.getMessage());
            return null;
        }
    }

    @Override
    public List<SubtitleCue> transcribeWithGroq(String relativeAudioPath) {
        if (relativeAudioPath == null || relativeAudioPath.isBlank()) {
            return null;
        }
        Path fullPath = uploadDir.getParent().resolve(relativeAudioPath).normalize();
        return transcribeWithGroq(fullPath);
    }

    /**
     * Gửi POST multipart/form-data tới Groq Whisper. Tách riêng để test có thể override
     * mà không cần gọi mạng thật.
     */
    protected String sendGroqRequest(Path audioFile) throws IOException, InterruptedException {
        byte[] fileBytes = Files.readAllBytes(audioFile);
        String boundary = "----TnEnglishGroqBoundary" + System.nanoTime();
        byte[] body = buildGroqMultipartBody(boundary, audioFile.getFileName().toString(), fileBytes);

        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(GROQ_TRANSCRIPTION_URL))
                .timeout(Duration.ofSeconds(GROQ_TIMEOUT_SECONDS))
                .header("Authorization", "Bearer " + groqApiKey)
                .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                .POST(HttpRequest.BodyPublishers.ofByteArray(body))
                .build();

        HttpResponse<String> response = groqHttpClient.send(
                request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            throw new IOException("Groq API HTTP " + response.statusCode() + ": " + abbreviate(response.body()));
        }
        return response.body();
    }

    private byte[] buildGroqMultipartBody(String boundary, String fileName, byte[] fileBytes) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        writeGroqFormField(out, boundary, "model", groqModel);
        writeGroqFormField(out, boundary, "response_format", "verbose_json");
        writeGroqFormField(out, boundary, "language", "en");

        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"file\"; filename=\"" + fileName + "\"\r\n")
                .getBytes(StandardCharsets.UTF_8));
        out.write("Content-Type: audio/mpeg\r\n\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(fileBytes);
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
        out.write(("--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return out.toByteArray();
    }

    private void writeGroqFormField(ByteArrayOutputStream out, String boundary, String name, String value)
            throws IOException {
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"" + name + "\"\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(value.getBytes(StandardCharsets.UTF_8));
        out.write("\r\n".getBytes(StandardCharsets.UTF_8));
    }

    private String abbreviate(String value) {
        if (value == null) {
            return "";
        }
        return value.length() > GROQ_ERROR_BODY_MAX_CHARS ? value.substring(0, GROQ_ERROR_BODY_MAX_CHARS) : value;
    }

    /**
     * Parse JSON {@code verbose_json} của Groq Whisper: đọc mảng {@code segments[]}, lấy
     * {@code start}, {@code end}, {@code text}; lọc bỏ segment nhạc/nhiễu/rác (nhờ
     * {@link #cleanText} và ngưỡng confidence) để tạo danh sách câu dictation chuẩn xác.
     */
    public List<SubtitleCue> parseGroqResponse(String json) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (json == null || json.isBlank()) {
            return cues;
        }

        JsonNode root;
        try {
            root = OBJECT_MAPPER.readTree(json);
        } catch (IOException e) {
            log.warn("Không parse được JSON Groq Whisper: {}", e.getMessage());
            return cues;
        }

        JsonNode segments = root.path("segments");
        if (!segments.isArray()) {
            return cues;
        }

        for (JsonNode segment : segments) {
            if (segment.path("no_speech_prob").asDouble(0.0) > GROQ_MAX_NO_SPEECH_PROB) {
                continue;
            }
            if (segment.has("avg_logprob") && segment.path("avg_logprob").asDouble(0.0) < GROQ_MIN_AVG_LOGPROB) {
                continue;
            }

            double start = segment.path("start").asDouble(-1);
            double end = segment.path("end").asDouble(-1);
            String text = cleanText(segment.path("text").asText(""));
            if (text.isBlank() || start < 0 || end <= start) {
                continue;
            }
            cues.add(new SubtitleCue(start, end, text));
        }
        return cues;
    }

    @Override
    public String downloadThumbnail(String youtubeUrl, Long lessonId) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        validateYoutubeUrl(cleanUrl);

        Path lessonDir = uploadDir.resolve(String.valueOf(lessonId));
        createDirectory(lessonDir);

        Path outputFile = lessonDir.resolve("thumbnail.%(ext)s");

        ProcessBuilder pb = new ProcessBuilder(
                ytDlpPath,
                "--extractor-args", "youtube:player_client=android",
                "--write-thumbnail",
                "--skip-download",
                "--convert-thumbnails", "jpg",
                "-o", outputFile.toString(),
                "--no-playlist",
                cleanUrl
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
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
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

        String sub = tryDownloadSubtitles(youtubeUrl, lessonDir, "en", false);
        if (sub != null) return sub;

        return tryDownloadSubtitles(youtubeUrl, lessonDir, "en", true);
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

    private String tryDownloadSubtitles(String youtubeUrl, Path lessonDir, String lang, boolean autoGenerated) {
        String cleanUrl = normalizeYoutubeUrl(youtubeUrl);
        // Output template: subs.<lang>.%(ext)s
        // yt-dlp tạo .json3 / .srv1 / .vtt / .srt tùy định dạng có sẵn (xem --sub-format)
        String outTemplate = lessonDir.resolve("subs." + lang + ".%(ext)s").toString();

        java.util.List<String> args = new java.util.ArrayList<>();
        args.add(ytDlpPath);
        args.add("--extractor-args");
        args.add("youtube:player_client=android");
        args.add("--write-subs");
        if (autoGenerated) {
            args.add("--write-auto-sub");
        }
        args.add("--sub-lang");
        args.add(lang);
        args.add("--sub-format");
        args.add("json3/srv1/vtt/srt/best");
        args.add("--skip-download");
        args.add("-o");
        args.add(outTemplate);
        args.add("--no-playlist");
        args.add(cleanUrl);

        ProcessBuilder pb = new ProcessBuilder(args);
        pb.redirectErrorStream(true);

        try {
            runProcess(pb, DOWNLOAD_TIMEOUT_SECONDS, "yt-dlp subtitles", ErrorCode.DICTATION_DOWNLOAD_FAILED);
        } catch (AppException ex) {
            return null;
        }

        // Tìm file thực tế đã tải theo đúng thứ tự ưu tiên --sub-format:
        // json3 (word-level chính xác) > srv1 > vtt > srt.
        Path selected = selectPreferredSubtitle(lessonDir, "subs." + lang + ".");
        if (selected != null) {
            String lid = lessonDir.getFileName().toString();
            return "dictation/" + lid + "/" + selected.getFileName();
        }
        return null;
    }

    /**
     * Chọn file phụ đề đã tải theo thứ tự ưu tiên {@code json3 > srv1 > vtt > srt}.
     * Việc duyệt thư mục không đảm bảo thứ tự nên phải tự xếp hạng.
     */
    private Path selectPreferredSubtitle(Path lessonDir, String prefix) {
        String[] priority = {".json3", ".srv1", ".vtt", ".srt"};
        List<Path> candidates = new ArrayList<>();
        try (var ds = Files.newDirectoryStream(lessonDir, prefix + "*")) {
            for (Path p : ds) {
                String name = p.getFileName().toString().toLowerCase();
                for (String ext : priority) {
                    if (name.endsWith(ext)) {
                        candidates.add(p);
                        break;
                    }
                }
            }
        } catch (IOException ignored) {
            return null;
        }
        for (String ext : priority) {
            for (Path p : candidates) {
                if (p.getFileName().toString().toLowerCase().endsWith(ext)) {
                    return p;
                }
            }
        }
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

            if (lowerName.endsWith(".json3")) {
                return parseJson3(content);
            } else if (lowerName.endsWith(".srv1") || content.contains("<transcript")) {
                return parseSrv1(content);
            } else if (lowerName.endsWith(".vtt") || content.toLowerCase().startsWith("webvtt")) {
                return parseVtt(content);
            } else {
                return parseSrt(content);
            }
        } catch (IOException e) {
            log.error("Không đọc được file phụ đề: {}", relativeSubPath, e);
            throw new AppException(ErrorCode.DICTATION_SUBTITLE_PARSE_FAILED);
        }
    }

    private static final Pattern SRV1_TEXT_PATTERN = Pattern.compile(
            "<text\\s+start=\"([0-9.]+)\"\\s+dur=\"([0-9.]+)\"[^>]*>(.*?)</text>",
            Pattern.DOTALL
    );

    /**
     * Parse định dạng chuẩn srv1 / timedtext XML của YouTube (được các thư viện như
     * youtube-transcript-api sử dụng):
     * Cung cấp mốc start và duration chính xác cho từng dòng phát âm trực tiếp từ
     * Google ASR, không bị cuộn chồng lấn như WebVTT teleprompter.
     *
     * <p>Lưu ý: trường {@code dur} của srv1 là thời gian hiển thị teleprompter của
     * YouTube nên thường kéo dài 3-4 giây đè sang cue kế tiếp. Vì vậy endTime được
     * cắt lại bằng {@link #normalizeClipEndTimes} để không vượt quá startTime của cue
     * sau; riêng cue cuối cùng được kiểm tra duration hợp lý để không kéo vào nhạc outro.
     */
    public List<SubtitleCue> parseSrv1(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (content == null || content.isBlank()) return cues;

        var matcher = SRV1_TEXT_PATTERN.matcher(content);
        while (matcher.find()) {
            try {
                double start = Double.parseDouble(matcher.group(1));
                double dur = Double.parseDouble(matcher.group(2));
                String rawText = matcher.group(3);
                String text = cleanText(HtmlUtils.htmlUnescape(rawText));
                // Cue chỉ có nhạc/hiệu ứng bị cleanText làm rỗng nên tự động bị loại.
                if (!text.isBlank()) {
                    cues.add(new SubtitleCue(start, start + dur, text));
                }
            } catch (NumberFormatException ignored) {}
        }
        return normalizeClipEndTimes(cues);
    }

    /**
     * Parse định dạng JSON3 (timedtext json của YouTube, thường là bản auto-caption có
     * word-level timing). Cấu trúc:
     * {@code {"events":[{"tStartMs":..,"dDurationMs":..,"segs":[{"utf8":"..","tOffsetMs":..}]}]}}.
     *
     * <ul>
     *   <li>Bỏ event không có {@code segs}, hoặc segs chỉ chứa nhạc/hiệu ứng.</li>
     *   <li>Nối text từ {@code segs[]}. Nếu có {@code tOffsetMs} (word-level) thì dùng
     *       mốc đó; nếu không thì phân bổ theo tỉ lệ từ trong speech window.</li>
     *   <li>BẮT BUỘC chuẩn hoá: {@code cue[i].endTime} không vượt quá
     *       {@code cue[i+1].startTime}.</li>
     * </ul>
     */
    public List<SubtitleCue> parseJson3(String content) {
        List<SubtitleCue> cues = new ArrayList<>();
        if (content == null || content.isBlank()) return cues;

        JsonNode root;
        try {
            root = OBJECT_MAPPER.readTree(content);
        } catch (IOException e) {
            log.warn("Không parse được JSON3 subtitle: {}", e.getMessage());
            return cues;
        }

        JsonNode events = root.path("events");
        if (!events.isArray()) return cues;

        List<Json3Event> parsed = new ArrayList<>();
        // Mốc bắt đầu của MỌI event có segs (kể cả event chỉ có nhạc/hiệu ứng). Dùng để
        // chặn endTime của câu nói cuối cùng lại ngay trước đoạn nhạc/outro thay vì kéo
        // dài tới tận cuối video (dDurationMs của YouTube rất "hào phóng" với cue cuối).
        List<Double> allEventStarts = new ArrayList<>();
        for (JsonNode event : events) {
            JsonNode segs = event.path("segs");
            if (!segs.isArray() || segs.isEmpty()) continue; // event không có segs
            if (event.has("tStartMs")) {
                allEventStarts.add(event.path("tStartMs").asDouble() / 1000.0);
            }

            List<String> words = new ArrayList<>();
            List<Double> offsets = new ArrayList<>();
            boolean hasOffset = false;
            for (JsonNode seg : segs) {
                String utf8 = seg.path("utf8").asText("");
                String cleaned = cleanText(utf8.replace('\n', ' '));
                if (cleaned.isBlank()) continue; // seg chỉ có nhạc/hiệu ứng
                words.add(cleaned);
                if (seg.has("tOffsetMs")) {
                    offsets.add(seg.path("tOffsetMs").asDouble() / 1000.0);
                    hasOffset = true;
                } else {
                    offsets.add(null);
                }
            }
            if (words.isEmpty()) continue; // event chỉ phát nhạc, không có lời nói

            double start = event.has("tStartMs") ? event.path("tStartMs").asDouble() / 1000.0 : -1;
            if (start < 0) {
                for (Double off : offsets) {
                    if (off != null) { start = off; break; }
                }
                if (start < 0) start = 0;
            }

            double declaredEnd = event.has("dDurationMs") && event.path("dDurationMs").asDouble() > 0
                    ? start + event.path("dDurationMs").asDouble() / 1000.0
                    : -1;
            parsed.add(new Json3Event(start, declaredEnd, words, hasOffset ? offsets : null));
        }

        for (int i = 0; i < parsed.size(); i++) {
            Json3Event ev = parsed.get(i);
            double eventEnd = ev.declaredEnd();
            if (eventEnd <= ev.start()) {
                // Không có dDurationMs: speech window kéo tới event kế tiếp.
                eventEnd = (i + 1 < parsed.size()) ? parsed.get(i + 1).start() : -1;
            }
            if (eventEnd <= ev.start()) {
                eventEnd = ev.start() + estimateSpeechDuration(String.join(" ", ev.words()));
            }

            if (ev.offsets() != null && ev.words().size() > 1) {
                // Word-level: tOffsetMs là mốc tương đối so với tStartMs của event.
                double cursor = ev.start();
                for (int k = 0; k < ev.words().size(); k++) {
                    Double off = ev.offsets().get(k);
                    double wordStart = off != null ? ev.start() + off : cursor;
                    double wordEnd = eventEnd;
                    if (k + 1 < ev.words().size() && ev.offsets().get(k + 1) != null) {
                        wordEnd = ev.start() + ev.offsets().get(k + 1);
                    }
                    if (wordEnd <= wordStart) {
                        wordEnd = eventEnd > wordStart ? eventEnd : wordStart + MIN_CUE_DURATION_SECONDS;
                    }
                    cues.add(new SubtitleCue(wordStart, wordEnd, ev.words().get(k)));
                    cursor = wordEnd;
                }
            } else {
                // Phân bổ theo tỉ lệ từ trong speech window [start, eventEnd].
                cues.add(new SubtitleCue(ev.start(), eventEnd, String.join(" ", ev.words())));
            }
        }

        // Ranh giới cứng ngay sau câu nói cuối cùng: start của event kế tiếp (thường là
        // nhạc outro). Nếu không có thì -1 và dùng ước lượng theo tốc độ nói.
        double lastSpeechStart = parsed.isEmpty() ? -1 : parsed.get(parsed.size() - 1).start();
        double trailingBoundary = -1;
        for (double eventStart : allEventStarts) {
            if (eventStart > lastSpeechStart + 1e-6) {
                trailingBoundary = (trailingBoundary < 0) ? eventStart : Math.min(trailingBoundary, eventStart);
            }
        }

        return normalizeClipEndTimes(cues, trailingBoundary);
    }

    private record Json3Event(double start, double declaredEnd, List<String> words, List<Double> offsets) {}

    /**
     * Chuẩn hoá endTime cho danh sách cue:
     * <ul>
     *   <li>Mọi cue i: {@code endTime[i] = min(endTime[i], startTime[i+1])} để không đè
     *       mốc thời gian của cue kế tiếp (bỏ cue bị đè hoàn toàn).</li>
     *   <li>Cue cuối cùng không có cue sau để chặn: cắt tại ranh giới nhạc/outro nếu biết,
     *       nếu không thì giới hạn theo tốc độ nói để không kéo dài vào nhạc outro.</li>
     * </ul>
     */
    private List<SubtitleCue> normalizeClipEndTimes(List<SubtitleCue> cues) {
        return normalizeClipEndTimes(cues, -1);
    }

    private List<SubtitleCue> normalizeClipEndTimes(List<SubtitleCue> cues, double trailingBoundary) {
        List<SubtitleCue> result = new ArrayList<>();
        for (int i = 0; i < cues.size(); i++) {
            SubtitleCue cue = cues.get(i);
            double start = cue.startTime();
            double end = cue.endTime();

            if (i + 1 < cues.size()) {
                end = Math.min(end, cues.get(i + 1).startTime());
                if (end <= start) continue; // bị cue sau đè hoàn toàn / dữ liệu lỗi
            } else if (trailingBoundary > start) {
                // Biết mốc event kế tiếp (nhạc/outro): cắt ngay đó.
                end = Math.min(end, trailingBoundary);
                if (end <= start) end = start + MIN_CUE_DURATION_SECONDS;
            } else {
                // Không biết mốc sau: chỉ cho phép dài tối đa theo tốc độ nói thực tế
                // (cộng biên độ nhỏ), tuyệt đối không dùng mốc dDurationMs kéo vào outro.
                double speechCap = estimateSpeechDuration(cue.text()) + TRAILING_SPEECH_TOLERANCE_SECONDS;
                double cap = Math.min(MAX_TRAILING_CUE_DURATION_SECONDS, speechCap);
                end = Math.min(end, start + Math.max(cap, MIN_CUE_DURATION_SECONDS));
                if (end <= start) end = start + MIN_CUE_DURATION_SECONDS;
            }
            result.add(new SubtitleCue(start, end, cue.text()));
        }
        return result;
    }

    private double estimateSpeechDuration(String text) {
        return Math.max(1.0, countWords(text) * SPEECH_RATE_SECONDS_PER_WORD);
    }

    private record RawCue(double start, double end, List<String> textLines) {}

    private List<SubtitleCue> parseVtt(String content) {
        String[] lines = content.split("\\r?\\n");

        List<RawCue> rawCues = new ArrayList<>();
        boolean hasInlineTimestamps = false;
        int i = 0;
        while (i < lines.length) {
            if (lines[i].contains("-->")) {
                Timing t = parseTimingLine(lines[i].trim());
                i++;
                List<String> textLines = new ArrayList<>();
                while (i < lines.length && !lines[i].isEmpty()) {
                    if (INLINE_TIMESTAMP_PATTERN.matcher(lines[i]).find()) {
                        hasInlineTimestamps = true;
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
        if (hasInlineTimestamps) {
            String prevText = null;
            for (RawCue rc : rawCues) {
                boolean cueHasInlineTimestamps = rc.textLines().stream()
                        .anyMatch(line -> INLINE_TIMESTAMP_PATTERN.matcher(line).find());

                StringBuilder buf = new StringBuilder();
                for (String raw : rc.textLines()) {
                    if (cueHasInlineTimestamps && !INLINE_TIMESTAMP_PATTERN.matcher(raw).find()) {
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
                if (rc.end() > rc.start()) {
                    cues.add(new SubtitleCue(rc.start(), rc.end(), text));
                    prevText = text;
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
        if (text == null) return "";
        return text.replaceAll("\\s+", " ").trim();
    }

    @Override
    public List<DictationSentenceRequest> cuesToDictationSentences(List<SubtitleCue> cues) {
        List<DictationSentenceRequest> sentences = new ArrayList<>();
        if (cues == null || cues.isEmpty()) return sentences;

        // Loại bỏ hoàn toàn cue chỉ chứa nhạc/hiệu ứng (đặc biệt nhạc outro ở cuối)
        // để không sinh ra câu dictation chỉ phát nhạc và không để mốc cuối kéo vào outro.
        cues = speechCuesOnly(cues);
        if (cues.isEmpty()) return sentences;

        // Tách mỗi cue tại dấu đổi người nói ">>" và lọc sạch ký tự này khỏi transcript.
        // Đây là ranh giới câu BẮT BUỘC (xem {@link CueSegment#speakerBoundaryBefore()}).
        List<CueSegment> segments = splitAtSpeakerChanges(cues);
        if (segments.isEmpty()) return sentences;

        StringBuilder buf = new StringBuilder();
        double segStart = -1;
        double lastEnd = 0;
        int words = 0;

        boolean documentHasPunctuation = segments.stream()
                .anyMatch(s -> s.cue() != null && hasTerminalPunctuation(cleanText(s.cue().text())));

        for (CueSegment segment : segments) {
            SubtitleCue cue = segment.cue();
            if (cue == null) {
                continue;
            }

            // Từ chối cue có thời gian không hợp lệ, âm, vô cực, hoặc endTime <= startTime
            if (Double.isNaN(cue.startTime()) || Double.isNaN(cue.endTime())
                    || Double.isInfinite(cue.startTime()) || Double.isInfinite(cue.endTime())
                    || cue.startTime() < 0 || cue.endTime() <= cue.startTime()) {
                continue;
            }

            String t = cleanText(cue.text());
            if (t.isBlank()) {
                continue;
            }

            int cueWords = countWords(t);
            if (cueWords == 0) {
                continue;
            }

            // Đổi người nói là ranh giới câu bắt buộc: đóng câu đang gom trước khi mở câu mới.
            if (segment.speakerBoundaryBefore() && buf.length() > 0) {
                addSentence(sentences, buf, segStart, lastEnd);
                buf.setLength(0);
                words = 0;
                segStart = -1;
            }

            // Khi buf đang gom câu dở dang và cue này có dấu kết thúc câu ở giữa:
            // Tách phần đầu để hoàn tất câu trong buf, phần còn lại bắt đầu câu mới.
            if (buf.length() > 0) {
                String[] internalParts = INTERNAL_SENTENCE_BOUNDARY.split(t);
                if (internalParts.length > 1) {
                    String tail = internalParts[0].trim();
                    String tailLastWord = getLastWord(tail);

                    // Không ngắt nếu phần đuôi kết thúc bằng từ viết tắt (Mr., Dr., etc.)
                    // hoặc chỉ là 1 từ cảm thán đơn lẻ (Hi., No.)
                    boolean isProtected = isAbbreviation(tailLastWord) || countWords(tail) < 2;

                    if (!isProtected) {
                        buf.append(" ").append(tail);
                        words += countWords(tail);

                        double cueSpan = cue.endTime() - cue.startTime();
                        int part0Words = countWords(tail);
                        double splitTime = cue.startTime() + (cueWords > 0 ? cueSpan * ((double) part0Words / cueWords) : cueSpan / 2);

                        addSentence(sentences, buf, segStart, splitTime);
                        buf.setLength(0);
                        words = 0;

                        String remainder = t.substring(internalParts[0].length()).trim();
                        segStart = splitTime;
                        buf.append(remainder);
                        words = countWords(remainder);
                        lastEnd = cue.endTime();

                        if (hasTerminalPunctuation(remainder) && !isAbbreviation(getLastWord(remainder))) {
                            addSentence(sentences, buf, segStart, lastEnd);
                            buf.setLength(0);
                            words = 0;
                            segStart = -1;
                        }
                        continue;
                    }
                }
            }

            // Kiểm tra khoảng lặng âm thanh tự nhiên trước cue này
            if (segStart >= 0 && lastEnd > 0) {
                double silenceGap = cue.startTime() - lastEnd;
                double currentAccumDuration = lastEnd - segStart;
                boolean hasNaturalPause = (silenceGap >= LARGE_SILENCE_GAP_SECONDS && words >= 2)
                        || (silenceGap >= SILENCE_GAP_THRESHOLD_SECONDS && (words >= MIN_SENTENCE_WORDS || currentAccumDuration >= MIN_SENTENCE_DURATION));

                if (hasNaturalPause && buf.length() > 0) {
                    addSentence(sentences, buf, segStart, lastEnd);
                    buf.setLength(0);
                    words = 0;
                    segStart = -1;
                }
            }

            if (segStart < 0) segStart = cue.startTime();
            // Giữ mốc kết thúc đơn điệu tăng: nếu cue bị chồng lấn (cue.end nhỏ hơn
            // mốc đã tích luỹ) thì không kéo lùi thời gian của cả câu.
            lastEnd = Math.max(lastEnd, cue.endTime());
            if (buf.length() > 0) buf.append(" ");
            buf.append(t);
            words += cueWords;
            double duration = lastEnd - segStart;

            boolean shouldSplit = false;
            String lastWord = getLastWord(t);

            // 1. Kiểm tra dấu kết thúc câu chuẩn (. ! ? ...) ngoại trừ từ viết tắt (Dr., Mr.)
            if (hasTerminalPunctuation(t) && !isAbbreviation(lastWord)) {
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
                addSentence(sentences, buf, segStart, lastEnd);
                buf.setLength(0);
                words = 0;
                segStart = -1;
            }
        }

        if (buf.length() > 0) {
            addSentence(sentences, buf, segStart >= 0 ? segStart : lastEnd - Math.min(3, lastEnd), lastEnd);
        }

        normalizeBoundaries(sentences);

        return sentences;
    }

    /**
     * Chuẩn hoá ranh giới giữa các câu liên tiếp:
     * - Không kéo lùi startTime của câu sau vào câu trước để tránh phát lại từ của câu trước.
     * - Chỉ clamp endTime của câu trước khi nó chồng lấn với startTime của câu sau, lùi về
     *   trước startTime câu sau {@value #SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS}s để tạo khoảng
     *   lặng tự nhiên giữa 2 câu.
     */
    private void normalizeBoundaries(List<DictationSentenceRequest> sentences) {
        for (int i = 0; i < sentences.size() - 1; i++) {
            DictationSentenceRequest current = sentences.get(i);
            DictationSentenceRequest next = sentences.get(i + 1);

            if (current.endTime() > next.startTime() - SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS) {
                double safeEnd = next.startTime() - SENTENCE_BOUNDARY_SAFETY_GAP_SECONDS;
                if (safeEnd > current.startTime() + MIN_TRIMMED_SENTENCE_DURATION) {
                    sentences.set(i, new DictationSentenceRequest(
                            current.orderIndex(),
                            current.startTime(),
                            safeEnd,
                            current.transcript()
                    ));
                }
            }
        }
    }

    /**
     * Giữ lại duy nhất các cue thực sự có lời nói; loại các cue chỉ có nhạc/hiệu ứng
     * (sau {@link #cleanText} trở thành rỗng). Nhờ đó cue cuối cùng là cue có lời nói,
     * và mốc endTime của câu cuối không bị kéo vào đoạn nhạc nền outro.
     */
    private List<SubtitleCue> speechCuesOnly(List<SubtitleCue> cues) {
        List<SubtitleCue> filtered = new ArrayList<>();
        for (SubtitleCue cue : cues) {
            if (cue == null) continue;
            if (cleanText(cue.text()).isBlank()) continue;
            filtered.add(cue);
        }
        return filtered;
    }

    /**
     * Cue đã tách theo dấu đổi người nói và có kèm cờ báo "đây là mở đầu một người nói
     * mới". Cờ này buộc bộ gom câu phải đóng câu đang dở trước khi nối thêm nội dung.
     */
    private record CueSegment(SubtitleCue cue, boolean speakerBoundaryBefore) {}

    /**
     * Tách một cue chứa dấu đổi người nói ({@code >>}) thành các cue con theo từng người
     * nói, LỌC SẠCH dấu {@code >>} khỏi nội dung. Thời gian của các cue con KHÔNG nội suy
     * tuyến tính trên toàn bộ {@code cue.end - cue.start} (dễ bị YouTube kéo dài vào nhạc
     * outro) mà dùng ước lượng tốc độ nói tiếng Anh; chỉ co lại khi khoảng thời gian thật
     * ngắn hơn tổng thời lượng ước lượng.
     *
     * <p>Ranh giới giữa 2 cue con liên tiếp được đánh dấu để bảo đảm luôn ngắt câu.
     */
    private List<CueSegment> splitAtSpeakerChanges(List<SubtitleCue> cues) {
        List<CueSegment> segments = new ArrayList<>();
        for (SubtitleCue cue : cues) {
            if (cue == null) continue;
            String raw = cue.text();
            if (raw == null || raw.isBlank() || !SPEAKER_CHANGE_PATTERN.matcher(raw).find()) {
                segments.add(new CueSegment(cue, false));
                continue;
            }

            List<String> parts = new ArrayList<>();
            for (String part : SPEAKER_CHANGE_PATTERN.split(raw)) {
                if (!part.isBlank()) parts.add(part.trim());
            }
            if (parts.isEmpty()) continue;
            if (parts.size() == 1) {
                segments.add(new CueSegment(
                        new SubtitleCue(cue.startTime(), cue.endTime(), parts.get(0)), false));
                continue;
            }

            double span = cue.endTime() - cue.startTime();
            double totalSpeech = 0;
            for (String part : parts) totalSpeech += estimateSpeechDuration(part);
            double scale = totalSpeech > 0 ? Math.min(1.0, span / totalSpeech) : 1.0;
            double totalDuration = totalSpeech * scale;

            // Chèn khoảng đệm giữa các lượt nói của 2 người khác nhau, lấy từ phần thời
            // gian còn dư của cue (span - totalDuration), tối đa SPEAKER_CHANGE_GAP_SECONDS.
            int gapCount = parts.size() - 1;
            double gap = gapCount > 0
                    ? Math.min(SPEAKER_CHANGE_GAP_SECONDS, Math.max(0, span - totalDuration) / gapCount)
                    : 0;

            double cursor = cue.startTime();
            for (int k = 0; k < parts.size(); k++) {
                String part = parts.get(k);
                double duration = estimateSpeechDuration(part) * scale;
                double end = Math.min(cue.endTime(), cursor + duration);
                if (end <= cursor) end = Math.min(cue.endTime(), cursor + MIN_CUE_DURATION_SECONDS);
                segments.add(new CueSegment(new SubtitleCue(cursor, end, part), k > 0));
                cursor = end + gap;
            }
        }
        return segments;
    }

    private void addSentence(List<DictationSentenceRequest> result, StringBuilder buffer, double start, double end) {
        if (end <= start || start < 0) {
            return;
        }
        String transcript = normalizeTranscript(buffer.toString());
        if (!transcript.isBlank()) {
            result.add(new DictationSentenceRequest(
                    result.size() + 1,
                    start,
                    end,
                    transcript
            ));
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
}
