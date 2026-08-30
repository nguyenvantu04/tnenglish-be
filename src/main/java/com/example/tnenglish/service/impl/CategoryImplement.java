package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.CategoryCreateRequest;
import com.example.tnenglish.dto.request.CategoryUpdateRequest;
import com.example.tnenglish.dto.response.CategoryResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.entity.Category;
import com.example.tnenglish.entity.VocabularySet;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.CategoryMapper;
import com.example.tnenglish.repository.CategoryRepository;
import com.example.tnenglish.repository.projection.VocabularySetsDto;
import com.example.tnenglish.service.interfaces.CategoryService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.List;

import static com.example.tnenglish.config.RedisCacheConfig.CACHE_CATEGORIES;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class CategoryImplement implements CategoryService {

    CategoryRepository categoryRepository;
    CategoryMapper categoryMapper;


    @Override
    @CacheEvict(value = CACHE_CATEGORIES, allEntries = true)
    public CategoryResponse create(CategoryCreateRequest request) {
        ensureNameAvailable(request.name(), null);
        Category category = categoryRepository.save(categoryMapper.toCategory(request));
        return categoryMapper.toCategoryResponse(category);
    }

    @Override
    @Transactional
    @CacheEvict(value = CACHE_CATEGORIES, allEntries = true)
    public CategoryResponse update(Long id, CategoryUpdateRequest request) {
        Category category = findActiveOrThrow(id);
        ensureNameAvailable(request.name(), category.getName());
        categoryMapper.updateCategory(request, category);
        return categoryMapper.toCategoryResponse(category);
    }

    @Override
    @Cacheable(value = CACHE_CATEGORIES, key = "#id")
    public CategoryResponse getById(Long id) {
        return categoryMapper.toCategoryResponse(findActiveOrThrow(id));
    }

    @Override
    @Transactional(readOnly = true)
    @Cacheable(value = CACHE_CATEGORIES,
            key = "'list:' + (#keyword == null ? '' : #keyword.trim()) + ':' + #pageable.pageNumber + ':' + #pageable.pageSize + ':' + #pageable.sort")
    public PageResponse<CategoryResponse> list(String keyword, Pageable pageable) {
        String normalized = StringUtils.hasText(keyword) ? keyword.trim() : null;
        Page<Category> page = normalized == null
                ? categoryRepository.findAllByRevokedAtIsNull(pageable)
                : categoryRepository.findByNameContainingIgnoreCaseAndRevokedAtIsNull(normalized, pageable);
        return PageResponse.of(page.map( categoryMapper::toCategoryResponse));
    }

    @Override
    @CacheEvict(value = CACHE_CATEGORIES, allEntries = true)
    public void delete(Long id) {
        Category category = findActiveOrThrow(id);

        List<VocabularySetsDto> vocabularySetsDto = categoryRepository.findActiveVocabularySetsByCategoryId(id);
        if(!vocabularySetsDto.isEmpty()){
            throw new AppException(ErrorCode.CATEGORY_IN_USE);
        }
        category.setRevokedAt(Instant.now());
        categoryRepository.save(category);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<CategoryResponse> listForAdmin(String keyword, Pageable pageable) {
        String normalized = StringUtils.hasText(keyword) ? keyword.trim() : null;
        Page<Category> page = normalized == null
                ? categoryRepository.findAll(pageable)
                : categoryRepository.findByNameContainingIgnoreCase(normalized, pageable);
        return PageResponse.of(page.map(categoryMapper::toCategoryResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public CategoryResponse getByIdForAdmin(Long id) {
        Category category = categoryRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.CATEGORY_NOT_FOUND));
        return categoryMapper.toCategoryResponse(category);
    }

    @Override
    @Transactional
    @CacheEvict(value = CACHE_CATEGORIES, allEntries = true)
    public CategoryResponse restore(Long id) {
        Category category = categoryRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.CATEGORY_NOT_FOUND));
        category.setRevokedAt(null);
        return categoryMapper.toCategoryResponse(categoryRepository.save(category));
    }

    private Category findActiveOrThrow(Long id) {
        return categoryRepository.findByIdAndRevokedAtIsNull(id)
                .orElseThrow(() -> new AppException(ErrorCode.CATEGORY_NOT_FOUND));
    }

    private void ensureNameAvailable(String newName, String currentName) {
        if (!StringUtils.hasText(newName)) return;
        if (newName.equalsIgnoreCase(currentName)) return;
        if (categoryRepository.existsByNameIgnoreCaseAndRevokedAtIsNull(newName)) {
            throw new AppException(ErrorCode.CATEGORY_ALREADY_EXISTS);
        }
    }
}
