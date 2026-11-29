package com.example.tnenglish.shadowingservice.service;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

/** Kiểm tra bản thu cho cả catalog và personal; không tin durationMs hoặc duration của container. */
@Component
public class RecordingAudioInspector {
    public static final long MAX_BYTES = 20L * 1024 * 1024;
    private static final int PCM_BYTES_PER_SECOND = 16000 * 2;
    private static final String FORMATS = "matroska,webm,mov,mp4,m4a,3gp,3g2,mj2,ogg,wav,mp3";
    private final String ffmpeg;
    private final String ffprobe;
    private final int configuredMaxSeconds;
    private final Semaphore slots = new Semaphore(2);

    public RecordingAudioInspector(
            @Value("${app.shadowing.ffmpeg-path:ffmpeg}") String ffmpeg,
            @Value("${app.personal-media.ffprobe:ffprobe}") String ffprobe,
            @Value("${app.shadowing.max-duration-seconds:120}") int configuredMaxSeconds) {
        this.ffmpeg = ffmpeg;
        this.ffprobe = ffprobe;
        this.configuredMaxSeconds = configuredMaxSeconds;
    }

    public int maxSeconds(String engine) {
        int cap = Math.min(configuredMaxSeconds, 120);
        return "azure".equals(engine) ? Math.min(cap, 30) : cap;
    }

    public enum Reason { INVALID, TOO_LONG, BUSY, UNAVAILABLE }

    public static class InspectionException extends RuntimeException {
        private final Reason reason;
        InspectionException(Reason reason) {
            super("Recording inspection: " + reason);
            this.reason = reason;
        }
        public Reason reason() { return reason; }
    }

    public record Inspection(int durationMs) {}

    public Inspection inspect(Path source, int maxSeconds) {
        // Giới hạn cứng kể cả khi cấu hình sai; Azure được caller giới hạn tiếp xuống 30s.
        if (maxSeconds < 1 || maxSeconds > 120) throw failure(Reason.UNAVAILABLE);
        if (!slots.tryAcquire()) throw failure(Reason.BUSY);
        try {
            if (!Files.isRegularFile(source) || Files.size(source) < 1 || Files.size(source) > MAX_BYTES)
                throw failure(Reason.INVALID);
            String streams = new String(run(List.of(ffprobe, "-v", "error",
                    "-protocol_whitelist", "file,pipe", "-format_whitelist", FORMATS,
                    "-show_entries", "stream=codec_type", "-of", "default=noprint_wrappers=1",
                    source.toString()), 15, 8192, false).content(), StandardCharsets.UTF_8);
            long audioStreams = streams.lines().filter("codec_type=audio"::equals).count();
            // Tránh đo track ngắn nhưng worker/provider lại chọn một track khác dài hơn.
            if (audioStreams != 1 || streams.contains("codec_type=video"))
                throw failure(Reason.INVALID);

            // WebM MediaRecorder thường không có duration. Đếm PCM đã giải mã, không dựa metadata.
            // Đọc tới max+1s để PHÁT HIỆN vượt giới hạn; tuyệt đối không cắt max rồi chấp nhận.
            long bytes = decodeBytes(source, maxSeconds);
            if (bytes == 0) throw failure(Reason.INVALID);
            return new Inspection((int) ((bytes * 1000 + PCM_BYTES_PER_SECOND - 1) / PCM_BYTES_PER_SECOND));
        } catch (IOException e) {
            throw failure(Reason.UNAVAILABLE);
        } finally {
            slots.release();
        }
    }

    private long decodeBytes(Path source, int maxSeconds) {
        return run(List.of(ffmpeg, "-nostdin", "-v", "error", "-xerror",
                "-protocol_whitelist", "file,pipe", "-format_whitelist", FORMATS,
                "-threads", "1", "-i", source.toString(), "-map", "0:a:0", "-vn", "-sn", "-dn",
                "-t", String.valueOf(maxSeconds + 1), "-threads", "1", "-filter_threads", "1",
                "-ac", "1", "-ar", "16000", "-c:a", "pcm_s16le", "-f", "s16le", "pipe:1"),
                30, (long) maxSeconds * PCM_BYTES_PER_SECOND, true).bytes();
    }

    private record Output(long bytes, byte[] content) {}

    /** Bounded stdout + timeout; stderr không đưa nội dung/path/credential vào response hoặc log. */
    private Output run(List<String> command, int seconds, long maxOutput, boolean countOnly) {
        Process process;
        try {
            process = new ProcessBuilder(command).redirectError(ProcessBuilder.Redirect.DISCARD).start();
        } catch (IOException e) {
            throw failure(Reason.UNAVAILABLE);
        }
        try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
            Future<Output> output = executor.submit(() -> {
                try (InputStream input = process.getInputStream(); var collected = new java.io.ByteArrayOutputStream()) {
                    byte[] buffer = new byte[8192];
                    long total = 0;
                    int n;
                    while ((n = input.read(buffer)) != -1) {
                        total += n;
                        if (total > maxOutput) throw failure(countOnly ? Reason.TOO_LONG : Reason.INVALID);
                        if (!countOnly) collected.write(buffer, 0, n);
                    }
                    return new Output(total, collected.toByteArray());
                }
            });
            try {
                Output result = output.get(seconds, TimeUnit.SECONDS);
                if (!process.waitFor(2, TimeUnit.SECONDS)) throw failure(Reason.UNAVAILABLE);
                if (process.exitValue() != 0) throw failure(Reason.INVALID);
                return result;
            } catch (ExecutionException e) {
                if (e.getCause() instanceof InspectionException failure) throw failure;
                throw failure(Reason.INVALID);
            } catch (TimeoutException e) {
                throw failure(Reason.UNAVAILABLE);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw failure(Reason.UNAVAILABLE);
            } finally {
                process.destroyForcibly();
                output.cancel(true);
            }
        } finally {
            if (process.isAlive()) process.destroyForcibly();
        }
    }

    private static InspectionException failure(Reason reason) { return new InspectionException(reason); }
}
