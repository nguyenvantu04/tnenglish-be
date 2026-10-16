package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dto.request.DictationSentenceRequest;
import com.example.tnenglish.dto.response.DictationLessonResponse;
import com.example.tnenglish.dto.response.DictationSentenceResponse;
import com.example.tnenglish.entity.DictationLesson;
import com.example.tnenglish.entity.DictationSentence;
import org.mapstruct.*;

@Mapper(componentModel = "spring")
public interface DictationMapper {

    // ===== Lesson =====


    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "sentences", ignore = true)
    @Mapping(target = "createdBy", ignore = true)
    @Mapping(target = "youtubeUrl", ignore = true)
    @Mapping(target = "audioUrl", ignore = true)
    @Mapping(target = "thumbnailUrl", ignore = true)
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

    DictationSentenceResponse toDictationSentenceResponse(DictationSentence sentence);
}
