package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.response.DueWordResponse;
import com.example.tnenglish.dto.response.UserVocabularyProgressResponse;
import com.example.tnenglish.entity.UserVocabularyProgress;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

/**
 * Map UserVocabularyProgress -> các response (gộp thông tin Vocabulary lồng bên trong).
 */
@Mapper(componentModel = "spring")
public interface UserVocabularyProgressMapper {

    @Mapping(source = "vocabulary.id", target = "vocabularyId")
    @Mapping(source = "vocabulary.word", target = "word")
    @Mapping(source = "vocabulary.meaning", target = "meaning")
    UserVocabularyProgressResponse toProgressResponse(UserVocabularyProgress progress);

    @Mapping(source = "id", target = "progressId")
    @Mapping(source = "vocabulary.id", target = "vocabularyId")
    @Mapping(source = "vocabulary.word", target = "word")
    @Mapping(source = "vocabulary.meaning", target = "meaning")
    @Mapping(source = "vocabulary.pronunciation", target = "pronunciation")
    @Mapping(source = "vocabulary.exampleSentence", target = "exampleSentence")
    @Mapping(source = "vocabulary.audioUrl", target = "audioUrl")
    @Mapping(source = "vocabulary.imageUrl", target = "imageUrl")
    @Mapping(source = "vocabulary.partOfSpeech", target = "partOfSpeech")
    @Mapping(source = "vocabulary.level", target = "level")
    DueWordResponse toDueWordResponse(UserVocabularyProgress progress);
}
