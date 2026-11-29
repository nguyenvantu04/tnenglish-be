package com.example.tnenglish.shadowingservice.personal;

import com.example.tnenglish.mediacore.MediaWordTiming;
import java.util.List;

/** Hợp đồng riêng của thư viện cá nhân; không dùng ID kho bài công khai. */
public final class PersonalMediaModels {
    private PersonalMediaModels() {}
    public record Sentence(int orderIndex, double startTime, double endTime, String transcript,
                           List<MediaWordTiming> wordTimings) {}
    public record Edit(long revision, String title, List<Sentence> sentences, String coverBase64) {}
    public record Answer(int version, int sentenceIndex, String answer) {}
    public record Progress(int version, String mode, int sentenceIndex, List<Integer> completed) {}
    public record Playback(String audioUrl, String videoUrl, String expiresAt) {}
}
