package com.example.tnenglish.shadowingservice.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.TimeUnit;

/**
 * Bọc ffmpeg để chuyển đổi bản ghi người dùng:
 * <ul>
 *   <li>{@link #toMp3}: webm/mp4 → mp3 để FE phát được trên MỌI trình duyệt
 *       (webm của Chrome không phát được trên Safari và ngược lại).</li>
 *   <li>{@link #toWav16kMono}: → wav PCM 16kHz mono 16-bit — định dạng BẮT BUỘC
 *       của Azure Speech REST pronunciation assessment.</li>
 * </ul>
 * Lệnh build tách ra method riêng để test asserts không cần chạy ffmpeg thật.
 */
@Component
@Slf4j
public class AudioTranscoder {

    private final String ffmpegPath;
    private final Duration timeout;

    public AudioTranscoder(@Value("${app.shadowing.ffmpeg-path:ffmpeg}") String ffmpegPath) {
        this.ffmpegPath = ffmpegPath;
        this.timeout = Duration.ofSeconds(60);
    }

    /** Chuyển sang mp3 (96kbps mono — đủ cho giọng nói, file nhỏ) đặt CẠNH file gốc. */
    public Path toMp3(Path input) throws IOException, InterruptedException {
        Path output = siblingWithExtension(input, ".mp3");
        runFfmpeg(buildToMp3Args(input, output));
        return output;
    }

    /** Chuyển sang wav PCM 16-bit 16kHz mono (Azure) — file tạm, caller tự dọn. */
    public Path toWav16kMono(Path input, Path output) throws IOException, InterruptedException {
        runFfmpeg(buildToWavArgs(input, output));
        return output;
    }

    /** Tham số lệnh mp3 — public static cho test verify không chạy process. */
    static List<String> buildToMp3Args(Path input, Path output) {
        return baseArgs(input, output, "-vn", "-ac", "1", "-codec:a", "libmp3lame", "-b:a", "96k");
    }

    /** Tham số lệnh wav 16kHz mono PCM 16-bit — public static cho test verify. */
    static List<String> buildToWavArgs(Path input, Path output) {
        return baseArgs(input, output, "-vn", "-ac", "1", "-ar", "16000", "-c:a", "pcm_s16le");
    }

    private static List<String> baseArgs(Path input, Path output, String... codecArgs) {
        List<String> args = new ArrayList<>();
        args.add("-y");                     // ghi đè output cũ (idempotent khi retry)
        args.add("-i");
        args.add(input.toString());
        args.addAll(List.of(codecArgs));
        args.add(output.toString());
        return args;
    }

    private void runFfmpeg(List<String> args) throws IOException, InterruptedException {
        List<String> command = new ArrayList<>();
        command.add(ffmpegPath);
        command.addAll(args);

        ProcessBuilder pb = new ProcessBuilder(command).redirectErrorStream(true);
        Process process = pb.start();
        // Đọc output để process không block khi buffer đầy.
        String output = new String(process.getInputStream().readAllBytes());

        boolean finished = process.waitFor(timeout.toMillis(), TimeUnit.MILLISECONDS);
        if (!finished) {
            process.destroyForcibly();
            throw new IOException("ffmpeg vượt quá " + timeout.toSeconds() + "s");
        }
        if (process.exitValue() != 0) {
            String tail = output.length() > 400 ? output.substring(output.length() - 400) : output;
            throw new IOException("ffmpeg exit " + process.exitValue() + ": " + tail);
        }
    }

    private static Path siblingWithExtension(Path input, String newExt) {
        String name = input.getFileName().toString();
        int dot = name.lastIndexOf('.');
        String base = dot > 0 ? name.substring(0, dot) : name;
        return input.resolveSibling(base + newExt);
    }

    /** Tạo file tạm dạng {prefix}-{uuid}.wav trong cùng thư mục — cho bản wav Azure. */
    public static Path tempWav(Path beside) throws IOException {
        Path tmp = beside.resolveSibling(
                "tmp-" + java.util.UUID.randomUUID() + ".wav");
        Files.deleteIfExists(tmp);
        return tmp;
    }
}
