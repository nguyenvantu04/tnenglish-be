package com.example.tnenglish.dictationworker.mapper;

import com.example.tnenglish.dictationworker.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationSentenceRequest;
import com.example.tnenglish.dictationworker.dto.response.DictationLessonResponse;
import com.example.tnenglish.dictationworker.dto.response.DictationSentenceResponse;
import com.example.tnenglish.dictationworker.entity.DictationLesson;
import com.example.tnenglish.dictationworker.entity.DictationSentence;
import org.mapstruct.*;

@Mapper(componentModel = "spring")
public interface DictationMapper {

    // ===== Lesson =====


    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "sentences", ignore = true)
    @Mapping(target = "createdById", ignore = true)
    @Mapping(target = "youtubeUrl", ignore = true)
    @Mapping(target = "audioUrl", ignore = true)
    @Mapping(target = "thumbnailUrl", ignore = true)
    @Mapping(target = "audioQualityReport", ignore = true)
    void updateDictationLesson(DictationLessonUpdateRequest request, @MappingTarget DictationLesson lesson);

    @Mapping(source = "sentences", target = "sentences")
    @Mapping(target = "sentenceCount", expression = "java(lesson.getSentences() != null ? lesson.getSentences().size() : 0)")
    DictationLessonResponse toDictationLessonResponse(DictationLesson lesson);

    // ===== Sentence =====

    @Mapping(target = "id", ignore = true)
    @Mapping(target = "lesson", ignore = true)
    @Mapping(target = "audioUrl", ignore = true)
    @Mapping(target = "createdAt", ignore = true)
    DictationSentence toDictationSentence(DictationSentenceRequest request);

    /**
     * {@code wordCount} không phải cột trong DB mà là số từ suy ra từ transcript
     * theo đúng quy tắc chấm điểm, nên được tính tại chỗ thay vì map tự động.
     * <p>{@code wordTimings} cũng vậy — được tính ở tầng service (cần căn chỉnh
     * theo thứ tự từ) nên mapper bỏ qua.
     */
    @Mapping(target = "wordCount",
            expression = "java(com.example.tnenglish.dictationworker.service.impl.DictationScorer.countWords(sentence.getTranscript()))")
    @Mapping(target = "wordLengths",
            expression = "java(com.example.tnenglish.dictationworker.service.impl.DictationScorer.wordLengths(sentence.getTranscript()))")
    @Mapping(target = "answerWords",
            expression = "java(com.example.tnenglish.dictationworker.service.impl.DictationScorer.normalizeWords(sentence.getTranscript()))")
    @Mapping(target = "wordTimings", ignore = true)
    DictationSentenceResponse toDictationSentenceResponse(DictationSentence sentence);
}
