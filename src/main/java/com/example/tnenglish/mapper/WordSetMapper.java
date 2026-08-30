package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.request.WordSetCreateRequest;
import com.example.tnenglish.dto.request.WordSetUpdateRequest;
import com.example.tnenglish.dto.response.WordSetResponse;
import com.example.tnenglish.entity.WordSet;
import org.mapstruct.BeanMapping;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;
import org.mapstruct.MappingTarget;
import org.mapstruct.NullValuePropertyMappingStrategy;

/**
 * Map WordSet <-> DTO. vocabularySet được resolve ở service.
 * wordCount truyền vào như tham số phụ (số từ trong unit).
 */
@Mapper(componentModel = "spring")
public interface WordSetMapper {

    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "vocabularySet", ignore = true)
    WordSet toWordSet(WordSetCreateRequest request);

    @Mapping(source = "wordSet.vocabularySet.id", target = "vocabularySetId")
    @Mapping(source = "wordSet.vocabularySet.name", target = "vocabularySetName")
    @Mapping(source = "wordCount", target = "wordCount")
    WordSetResponse toWordSetResponse(WordSet wordSet, long wordCount);

    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "vocabularySet", ignore = true)
    void updateWordSet(WordSetUpdateRequest request, @MappingTarget WordSet wordSet);
}
