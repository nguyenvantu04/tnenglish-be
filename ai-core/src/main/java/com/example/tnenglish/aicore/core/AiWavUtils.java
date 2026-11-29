package com.example.tnenglish.aicore.core;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;

/** Tiện ích tạo WAV PCM 16-bit dùng chung cho TTS và probe STT/Azure Speech. */
public final class AiWavUtils {

    private AiWavUtils() {
    }

    /** Tạo WAV im lặng PCM 16-bit mono hợp lệ trong RAM để probe endpoint âm thanh thật. */
    public static byte[] buildSilentWav(int sampleRate, int durationMs) {
        int numSamples = (sampleRate * durationMs) / 1000;
        byte[] pcm = new byte[numSamples * 2];
        return pcm16ToWav(pcm, sampleRate, 1);
    }

    /** Gắn tiêu đề RIFF/WAVE chuẩn vào buffer PCM 16-bit little-endian. */
    public static byte[] pcm16ToWav(byte[] pcm, int sampleRate, int channels) {
        int byteRate = sampleRate * channels * 2;
        int blockAlign = channels * 2;
        int totalDataLen = pcm.length + 36;
        ByteBuffer buf = ByteBuffer.allocate(44 + pcm.length).order(ByteOrder.LITTLE_ENDIAN);
        buf.put("RIFF".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(totalDataLen);
        buf.put("WAVE".getBytes(StandardCharsets.US_ASCII));
        buf.put("fmt ".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(16);
        buf.putShort((short) 1);
        buf.putShort((short) channels);
        buf.putInt(sampleRate);
        buf.putInt(byteRate);
        buf.putShort((short) blockAlign);
        buf.putShort((short) 16);
        buf.put("data".getBytes(StandardCharsets.US_ASCII));
        buf.putInt(pcm.length);
        buf.put(pcm);
        return buf.array();
    }
}
