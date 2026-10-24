package com.example.tnenglish.shadowingservice.service;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.nio.file.Path;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/** Verify tham số lệnh ffmpeg — không chạy process thật. */
class AudioTranscoderTest {

    @Test
    @DisplayName("mp3: mono libmp3lame 96k, ghi đè (-y), output cùng thư mục")
    void mp3ArgsAreCorrect() {
        Path in = Path.of("uploads/shadowing/abc.webm");
        Path out = Path.of("uploads/shadowing/abc.mp3");

        List<String> args = AudioTranscoder.buildToMp3Args(in, out);

        assertThat(args.subList(0, 3)).containsExactly("-y", "-i", in.toString());
        assertThat(args).contains("-vn", "-ac", "1", "-codec:a", "libmp3lame", "-b:a", "96k");
        assertThat(args.get(args.size() - 1)).isEqualTo(out.toString());
    }

    @Test
    @DisplayName("wav: PCM 16-bit 16kHz mono cho Azure")
    void wavArgsAreCorrect() {
        Path in = Path.of("uploads/shadowing/abc.webm");
        Path out = Path.of("uploads/shadowing/tmp-abc.wav");

        List<String> args = AudioTranscoder.buildToWavArgs(in, out);

        assertThat(args.subList(0, 3)).containsExactly("-y", "-i", in.toString());
        assertThat(args).contains("-ar", "16000", "-c:a", "pcm_s16le", "-ac", "1");
        assertThat(args.get(args.size() - 1)).isEqualTo(out.toString());
    }
}
