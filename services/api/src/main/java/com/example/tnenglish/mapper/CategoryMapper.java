package com.example.tnenglish.mapper;

import com.example.tnenglish.dto.request.CategoryCreateRequest;
import com.example.tnenglish.dto.request.CategoryUpdateRequest;
import com.example.tnenglish.dto.response.CategoryResponse;
import com.example.tnenglish.entity.Category;
import org.mapstruct.BeanMapping;
import org.mapstruct.Mapper;
import org.mapstruct.MappingTarget;
import org.mapstruct.NullValuePropertyMappingStrategy;

@Mapper(componentModel = "spring")
public interface CategoryMapper {

    Category toCategory(CategoryCreateRequest request);

    CategoryResponse toCategoryResponse(Category category);

    @BeanMapping(nullValuePropertyMappingStrategy = NullValuePropertyMappingStrategy.IGNORE)
    void updateCategory(CategoryUpdateRequest request, @MappingTarget Category category);
}
