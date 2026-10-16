package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.VocabularyResponse;
import com.example.tnenglish.entity.Vocabulary;
import com.example.tnenglish.mapper.VocabularyMapper;
import com.example.tnenglish.repository.VocabularyRepository;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import static com.example.tnenglish.config.RedisCacheConfig.CACHE_VOCABULARIES;


@Component
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class VocabularyListCache {

    VocabularyRepository vocabularyRepository;
    VocabularyMapper vocabularyMapper;


    @Cacheable(value = CACHE_VOCABULARIES,
            key = "'list:kw:' + (#keyword == null ? '' : #keyword) "
                    + "+ ':ws:' + #wordSetId + ':vs:' + #vocabularySetId "
                    + "+ ':prem:' + #premiumAccess "
                    + "+ ':' + #pageable.pageNumber + ':' + #pageable.pageSize + ':' + #pageable.sort")
    @Transactional(readOnly = true)
    public PageResponse<VocabularyResponse> getList(String keyword, Long wordSetId, Long vocabularySetId,
                                                    boolean premiumAccess, Pageable pageable) {
        Page<Vocabulary> page;
        if (StringUtils.hasText(keyword)) {
            page = vocabularyRepository.searchVisible(keyword, premiumAccess, pageable);
        } else if (wordSetId != null) {
            page = vocabularyRepository.findByWordSetIdAndRevokedAtIsNull(wordSetId, pageable);
        } else if (vocabularySetId != null) {
            page = vocabularyRepository.findByVocabularySetId(vocabularySetId, pageable);
        } else {
            page = vocabularyRepository.findAllVisible(premiumAccess, pageable);
        }
        return PageResponse.of(page.map(vocabularyMapper::toVocabularyResponse));
    }
}
