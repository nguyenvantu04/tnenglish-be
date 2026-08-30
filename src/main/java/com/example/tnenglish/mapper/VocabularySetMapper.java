package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.request.VocabularySetCreateRequest;
import com.example.tnenglish.dto.request.VocabularySetUpdateRequest;
import com.example.tnenglish.dto.response.VocabularySetResponse;
import com.example.tnenglish.entity.VocabularySet;
import org.mapstruct.BeanMapping;
import org.mapstruct.Mapping;
import org.mapstruct.Mapper;
import org.mapstruct.MappingTarget;
import org.mapstruct.NullValuePropertyMappingStrategy;

/**
 * Map VocabularySet <-> DTO.
 * - categories được resolve ở service (không map trực tiếp từ categoryIds).
 * - slug được service tự sinh khi tạo nếu request bỏ trống.
 * - wordSetCount / totalWords là số liệu đếm, truyền vào như tham số phụ.
 */
@Mapper(componentModel = "spring", uses = CategoryMapper.class)
public interface VocabularySetMapper {

    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "slug", ignore = true)
    @Mapping(target = "categories", ignore = true)
    VocabularySet toVocabularySet(VocabularySetCreateRequest request);

    @Mapping(target = "wordSetCount", source = "wordSetCount")
    @Mapping(target = "totalWords", source = "totalWords")
    VocabularySetResponse toVocabularySetResponse(VocabularySet vocabularySet, long wordSetCount, long totalWords);

    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "slug", ignore = true)
    @Mapping(target = "categories", ignore = true)
    void updateVocabularySet(VocabularySetUpdateRequest request, @MappingTarget VocabularySet vocabularySet);
}
