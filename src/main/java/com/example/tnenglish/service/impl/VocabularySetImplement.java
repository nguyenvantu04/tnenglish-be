package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.VocabularySetCreateRequest;
import com.example.tnenglish.dto.request.VocabularySetUpdateRequest;
import com.example.tnenglish.dto.response.VocabularySetResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.entity.Category;
import com.example.tnenglish.entity.VocabularySet;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.VocabularySetMapper;
import com.example.tnenglish.repository.CategoryRepository;
import com.example.tnenglish.repository.VocabularyRepository;
import com.example.tnenglish.repository.VocabularySetRepository;
import com.example.tnenglish.repository.WordSetRepository;
import com.example.tnenglish.service.interfaces.VocabularySetService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.text.Normalizer;
import java.time.Instant;
import java.util.HashSet;
import java.util.Set;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class VocabularySetImplement implements VocabularySetService {

    VocabularySetRepository vocabularySetRepository;
    WordSetRepository wordSetRepository;
    VocabularyRepository vocabularyRepository;
    CategoryRepository categoryRepository;
    VocabularySetMapper vocabularySetMapper;

    @Override
    @Transactional
    public VocabularySetResponse create(VocabularySetCreateRequest request) {
        VocabularySet set = vocabularySetMapper.toVocabularySet(request);

        if (set.getPlan() == null) set.setPlan(Plan.FREE);
        if (set.getDisplayOrder() == null) set.setDisplayOrder(0);
        if (set.getIsPublished() == null) set.setIsPublished(true);

        String base = StringUtils.hasText(request.slug()) ? request.slug() : request.name();
        set.setSlug(ensureUniqueSlug(slugify(base), null));
        set.setCategories(resolveCategories(request.categoryIds()));

        set = vocabularySetRepository.save(set);
        return toResponse(set);
    }

    @Override
    @Transactional
    public VocabularySetResponse update(Long id, VocabularySetUpdateRequest request) {
        VocabularySet set = findActiveOrThrow(id);

        vocabularySetMapper.updateVocabularySet(request, set);

        if (StringUtils.hasText(request.slug())) {
            set.setSlug(ensureUniqueSlug(slugify(request.slug()), set.getSlug()));
        }
        if (request.categoryIds() != null) {
            set.setCategories(resolveCategories(request.categoryIds()));
        }

        return toResponse(set);
    }

    @Override
    @Transactional(readOnly = true)
    public VocabularySetResponse getById(Long id) {
        return toResponse(findActiveOrThrow(id));
    }

    @Override
    @Transactional(readOnly = true)
    public VocabularySetResponse getBySlug(String slug) {
        VocabularySet set = vocabularySetRepository.findBySlugAndRevokedAtIsNull(slug)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_SET_NOT_FOUND));
        return toResponse(set);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<VocabularySetResponse> list(String keyword, Long categoryId, String categorySlug, Pageable pageable) {
        Page<VocabularySet> page;

        if (StringUtils.hasText(keyword)) {
            page = vocabularySetRepository
                    .findByNameContainingIgnoreCaseAndRevokedAtIsNullAndIsPublishedTrue(keyword.trim(), pageable);
        } else if (categoryId != null) {
            page = vocabularySetRepository.findByCategoryId(categoryId, pageable);
        } else if (StringUtils.hasText(categorySlug)) {
            page = vocabularySetRepository.findByCategorySlug(categorySlug.trim(), pageable);
        } else {
            page = vocabularySetRepository.findAllByRevokedAtIsNullAndIsPublishedTrue(pageable);
        }

        return PageResponse.of(page.map(this::toResponse));
    }

    @Override
    @Transactional
    public void delete(Long id) {
        VocabularySet set = findActiveOrThrow(id);
        set.setRevokedAt(Instant.now());
        vocabularySetRepository.save(set);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<VocabularySetResponse> listForAdmin(String keyword, Long categoryId, Pageable pageable) {
        Page<VocabularySet> page;

        if (StringUtils.hasText(keyword)) {
            page = vocabularySetRepository.findByNameContainingIgnoreCase(keyword.trim(), pageable);
        } else if (categoryId != null) {
            page = vocabularySetRepository.findByCategoryIdForAdmin(categoryId, pageable);
        } else {
            page = vocabularySetRepository.findAll(pageable);
        }

        return PageResponse.of(page.map(this::toResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public VocabularySetResponse getByIdForAdmin(Long id) {
        VocabularySet set = vocabularySetRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_SET_NOT_FOUND));
        return toResponse(set);
    }

    @Override
    @Transactional
    public VocabularySetResponse restore(Long id) {
        VocabularySet set = vocabularySetRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_SET_NOT_FOUND));
        set.getCategories().removeIf(category -> category.getRevokedAt() != null);
        set.setRevokedAt(null);
        return toResponse(vocabularySetRepository.save(set));
    }


    private VocabularySet findActiveOrThrow(Long id) {
        return vocabularySetRepository.findByIdAndRevokedAtIsNull(id)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_SET_NOT_FOUND));
    }

    private VocabularySetResponse toResponse(VocabularySet set) {
        long wordSetCount = wordSetRepository.countByVocabularySetIdAndRevokedAtIsNull(set.getId());
        long totalWords = vocabularyRepository.countByVocabularySetId(set.getId());
        return vocabularySetMapper.toVocabularySetResponse(set, wordSetCount, totalWords);
    }

    private Set<Category> resolveCategories(Set<Long> categoryIds) {
        Set<Category> categories = new HashSet<>();
        if (categoryIds == null || categoryIds.isEmpty()) {
            return categories;
        }
        for (Long categoryId : categoryIds) {
            if (categoryId == null) continue;
            Category category = categoryRepository.findByIdAndRevokedAtIsNull(categoryId)
                    .orElseThrow(() -> new AppException(ErrorCode.CATEGORY_NOT_FOUND));
            categories.add(category);
        }
        return categories;
    }

    private String slugify(String input) {
        String normalized = Normalizer.normalize(input.trim().toLowerCase(), Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "")
                .replace("đ", "d");
        String slug = normalized.replaceAll("[^a-z0-9]+", "-")
                .replaceAll("(^-|-$)", "");
        return slug.isEmpty() ? "set" : slug;
    }


    private String ensureUniqueSlug(String base, String currentSlug) {
        if (base.equals(currentSlug)) {
            return base;
        }
        String candidate = base;
        int suffix = 2;
        while (vocabularySetRepository.existsBySlugAndRevokedAtIsNull(candidate)) {
            candidate = base + "-" + suffix++;
        }
        return candidate;
    }
}
