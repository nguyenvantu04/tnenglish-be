package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.request.CategoryCreateRequest;
import com.example.tnenglish.dto.request.CategoryUpdateRequest;
import com.example.tnenglish.dto.response.CategoryResponse;
import com.example.tnenglish.dto.response.PageResponse;
import org.springframework.data.domain.Pageable;

public interface CategoryService {

    CategoryResponse create(CategoryCreateRequest request);

    CategoryResponse update(Long id, CategoryUpdateRequest request);

    CategoryResponse getById(Long id);

    PageResponse<CategoryResponse> list(String keyword, Pageable pageable);

    void delete(Long id);


    PageResponse<CategoryResponse> listForAdmin(String keyword, Pageable pageable);

    CategoryResponse getByIdForAdmin(Long id);

    CategoryResponse restore(Long id);
}
