package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.DictationSentenceRequest;
import com.example.tnenglish.entity.DictationLesson;
import com.example.tnenglish.entity.DictationSentence;
import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.mapper.DictationMapper;
import com.example.tnenglish.rabbitmq.message.DictationVideoDownloadMessage;
import com.example.tnenglish.repository.DictationLessonRepository;
import com.example.tnenglish.repository.DictationSentenceRepository;
import com.example.tnenglish.service.interfaces.AudioProcessingService;
import com.example.tnenglish.service.interfaces.DictationProcessingService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Slf4j
public class DictationProcessingImplement implements DictationProcessingService {

    DictationLessonRepository lessonRepository;
    DictationSentenceRepository sentenceRepository;
    AudioProcessingService audioProcessingService;
    DictationMapper dictationMapper;

    @Override
    @Transactional
    public DictationStatus processVideoDownload(DictationVideoDownloadMessage message) {
        DictationLesson lesson = lessonRepository.findById(message.lessonId()).orElse(null);
        if (lesson == null) {
            log.warn("Lesson {} không tồn tại, bỏ qua tin tải video", message.lessonId());
            return DictationStatus.FAILED;
        }

        try {
            String audioRel = audioProcessingService.downloadAudio(message.youtubeUrl(), lesson.getId());
            String thumbRel = audioProcessingService.downloadThumbnail(message.youtubeUrl(), lesson.getId());
            lesson.setAudioUrl(audioRel);
            lesson.setThumbnailUrl(thumbRel);

            String subRel = audioProcessingService.downloadSubtitles(
                    message.youtubeUrl(), lesson.getId());

            List<DictationSentence> sentences = new ArrayList<>();
            if (subRel != null) {
                List<AudioProcessingService.SubtitleCue> cues = audioProcessingService.parseSubtitles(subRel);
                List<DictationSentenceRequest> autoSents = audioProcessingService.cuesToDictationSentences(cues);

                for (DictationSentenceRequest sr : autoSents) {
                    DictationSentence s = dictationMapper.toDictationSentence(sr);
                    s.setLesson(lesson);

                    if (audioRel != null) {
                        try {
                            s.setAudioUrl(audioProcessingService.splitSentence(
                                    audioRel, sr.startTime(), sr.endTime(),
                                    lesson.getId(), sr.orderIndex()));
                        } catch (Exception ex) {
                            log.warn("Cắt câu {} thất bại: {}", sr.orderIndex(), ex.getMessage());
                        }
                    }
                    sentences.add(s);
                }
                sentenceRepository.saveAll(sentences);

                lesson.getSentences().clear();
                lesson.getSentences().addAll(sentences);
            } else {
                log.warn("Không có phụ đề cho lesson {}. Admin cần bổ sung thủ công.", lesson.getId());
            }

            lesson.setStatus(DictationStatus.DRAFT);
            lessonRepository.save(lesson);
            log.info("Xử lý lesson {} hoàn tất, chuyển sang DRAFT", lesson.getId());
            return DictationStatus.DRAFT;

        } catch (Exception e) {
            log.error("Tải/xử lý lesson {} lỗi: {}", lesson.getId(), e.getMessage(), e);
            lesson.setStatus(DictationStatus.FAILED);
            lessonRepository.save(lesson);
            return DictationStatus.FAILED;
        }
    }
}
