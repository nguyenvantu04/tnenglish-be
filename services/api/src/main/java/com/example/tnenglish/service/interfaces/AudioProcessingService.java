package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.DictationSentenceRequest;

import java.nio.file.Path;
import java.util.List;

public interface AudioProcessingService {


    String downloadAudio(String youtubeUrl, Long lessonId);


    String downloadThumbnail(String youtubeUrl, Long lessonId);



    String downloadSubtitles(String youtubeUrl, Long lessonId);


    String fetchYoutubeTitle(String youtubeUrl);


    record SubtitleCue(double startTime, double endTime, String text) {}


    List<SubtitleCue> parseSubtitles(String relativeSubPath);


    List<DictationSentenceRequest> cuesToDictationSentences(List<SubtitleCue> cues);


    /**
     * Transcribe file audio bằng Groq Cloud Whisper API.
     *
     * @return danh sách cue/câu từ Groq Whisper; {@code null} nếu chưa cấu hình API key,
     * file không tồn tại hoặc gọi Groq thất bại (để caller fallback sang phụ đề YouTube).
     */
    List<SubtitleCue> transcribeWithGroq(Path audioFile);


    /**
     * Transcribe file audio (đường dẫn tương đối trong thư mục uploads) bằng Groq Whisper.
     * Tiện cho tầng orchestration đã có sẵn relative path từ {@link #downloadAudio}.
     */
    List<SubtitleCue> transcribeWithGroq(String relativeAudioPath);
}
