package com.example.tnenglish.dictationworker.support;

import com.example.tnenglish.dictationworker.service.support.SentenceSilenceSnapper;
import com.example.tnenglish.dictationworker.service.support.SentenceSilenceSnapper.Bounds;
import com.example.tnenglish.dictationworker.service.support.SentenceSilenceSnapper.Silence;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Snap biên câu vào khoảng lặng THẬT.
 *
 * <p>Ca dưới đây là DỮ LIỆU THẬT của lesson 35 (cùng video lesson 33), do người dùng phát hiện:
 * câu #2 phát ra âm cuối của câu #1. Đo bằng ffmpeg: "Steve!" thật ra kéo tới ~12.65s (Whisper
 * khai 12.40), và có KHOẢNG LẶNG THẬT 12.65–12.95s trước khi "Look" bắt đầu (~12.95s).
 */
class SentenceSilenceSnapperTest {

    private static final double REAL_SILENCE_START = 12.65;
    private static final double REAL_SILENCE_END = 12.95;

    @Test
    @DisplayName("Whisper đặt biên sai (khe hở = 0) ⇒ snap phải tìm được khoảng lặng NẰM GẦN")
    void snapsWhenWhisperBoundaryIsWrongAndGapIsZero() {
        List<Bounds> bounds = List.of(
                new Bounds(0.0, 12.400),      // câu #1 theo Whisper (SAI: "Steve!" tới 12.65)
                new Bounds(12.400, 15.346));  // câu #2 theo Whisper (SAI: "Look" từ ~12.95)
        List<Silence> silences = List.of(
                new Silence(5.621, 8.103),        // intro
                new Silence(REAL_SILENCE_START, REAL_SILENCE_END),
                new Silence(15.250, 15.480));

        List<Bounds> out = SentenceSilenceSnapper.snap(bounds, silences, true);

        // Biên mới phải nằm TRONG khoảng lặng thật 12.65–12.95.
        assertThat(out.get(0).end())
                .as("câu #1 phải kéo tới trong khoảng lặng (không cụt 'Steve!')")
                .isBetween(REAL_SILENCE_START, REAL_SILENCE_END);
        assertThat(out.get(1).start())
                .as("câu #2 phải bắt đầu trong khoảng lặng (không phát đuôi câu #1)")
                .isBetween(REAL_SILENCE_START, REAL_SILENCE_END);
        // Hai cửa sổ không được chồng lấn.
        assertThat(out.get(0).end()).isLessThanOrEqualTo(out.get(1).start());
        // Câu #1 vẫn giữ intro.
        assertThat(out.get(0).start()).isZero();
    }

    @Test
    @DisplayName("Khoảng lặng QUÁ DÀI (phủ cả file) ⇒ KHÔNG dùng làm biên")
    void ignoresWholeFileSilence() {
        List<Bounds> bounds = List.of(new Bounds(0.0, 5.0), new Bounds(26.0, 32.0));
        List<Bounds> out = SentenceSilenceSnapper.snap(bounds, List.of(new Silence(0.0, 32.0)), true);

        assertThat(out.get(0).end()).isEqualTo(5.0);
        assertThat(out.get(1).start()).isEqualTo(26.0);
    }

    @Test
    @DisplayName("Không có khoảng lặng nào ⇒ giữ nguyên, nhưng VẪN giữ intro")
    void keepsBoundsButStillKeepsIntro() {
        List<Bounds> out = SentenceSilenceSnapper.snap(
                List.of(new Bounds(3.2, 5.0)), List.of(), true);

        assertThat(out.get(0).start()).isZero();
        assertThat(out.get(0).end()).isEqualTo(5.0);
    }
}
