package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.DictationSentenceRequest;

import java.util.List;

public interface AudioProcessingService {


    String downloadAudio(String youtubeUrl, Long lessonId);


    String downloadThumbnail(String youtubeUrl, Long lessonId);


    String splitSentence(String fullAudioRelativePath, double startTime, double endTime,
                         Long lessonId, int orderIndex);


    String downloadSubtitles(String youtubeUrl, Long lessonId);


    String fetchYoutubeTitle(String youtubeUrl);


    record SubtitleCue(double startTime, double endTime, String text) {}


    List<SubtitleCue> parseSubtitles(String relativeSubPath);


    List<DictationSentenceRequest> cuesToDictationSentences(List<SubtitleCue> cues);
}
