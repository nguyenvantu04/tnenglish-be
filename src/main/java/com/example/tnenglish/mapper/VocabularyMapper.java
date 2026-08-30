package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.request.VocabularyCreateRequest;
import com.example.tnenglish.dto.request.VocabularyUpdateRequest;
import com.example.tnenglish.dto.response.VocabularyResponse;
import com.example.tnenglish.entity.Vocabulary;
import org.mapstruct.*;

@Mapper(componentModel = "spring")
public interface VocabularyMapper {

    @Mapping(target = "wordSet", ignore = true)
    Vocabulary toVocabulary(VocabularyCreateRequest request);

    @Mapping(source = "wordSet.id", target = "wordSetId")
    @Mapping(source = "wordSet.name", target = "wordSetName")
    @Mapping(source = "wordSet.vocabularySet.id", target = "vocabularySetId")
    @Mapping(source = "wordSet.vocabularySet.name", target = "vocabularySetName")
    VocabularyResponse toVocabularyResponse(Vocabulary vocabulary);

    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "wordSet", ignore = true)
    void updateVocabulary(VocabularyUpdateRequest request, @MappingTarget Vocabulary vocabulary);
}
