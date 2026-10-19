package com.example.tnenglish.service.impl;

import com.example.tnenglish.dto.request.WordSetCreateRequest;
import com.example.tnenglish.dto.request.WordSetUpdateRequest;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.WordSetResponse;
import com.example.tnenglish.entity.VocabularySet;
import com.example.tnenglish.entity.WordSet;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.mapper.WordSetMapper;
import com.example.tnenglish.repository.VocabularyRepository;
import com.example.tnenglish.repository.VocabularySetRepository;
import com.example.tnenglish.repository.WordSetRepository;
import com.example.tnenglish.service.interfaces.WordSetService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class WordSetImplement implements WordSetService {

    WordSetRepository wordSetRepository;
    VocabularySetRepository vocabularySetRepository;
    VocabularyRepository vocabularyRepository;
    WordSetMapper wordSetMapper;
    VocabularyAccessService vocabularyAccessService;

    @Override
    @Transactional
    public WordSetResponse create(WordSetCreateRequest request) {
        VocabularySet set = findActiveSetOrThrow(request.vocabularySetId());

        WordSet wordSet = wordSetMapper.toWordSet(request);
        wordSet.setVocabularySet(set);

        Integer order = request.displayOrder() != null
                ? request.displayOrder()
                : (int) wordSetRepository.countByVocabularySetId(set.getId()) + 1;
        ensureOrderAvailable(set.getId(), order, null, null);
        wordSet.setDisplayOrder(order);

        wordSet = wordSetRepository.save(wordSet);
        return toResponse(wordSet);
    }

    @Override
    @Transactional
    public WordSetResponse update(Long id, WordSetUpdateRequest request) {
        WordSet wordSet = findActiveOrThrow(id);

        Long currentSetId = wordSet.getVocabularySet().getId();
        Integer currentOrder = wordSet.getDisplayOrder();

        if (request.vocabularySetId() != null) {
            VocabularySet set = findActiveSetOrThrow(request.vocabularySetId());
            wordSet.setVocabularySet(set);
        }
        Long targetSetId = request.vocabularySetId() != null ? request.vocabularySetId() : currentSetId;

        if (request.displayOrder() != null) {
            ensureOrderAvailable(targetSetId, request.displayOrder(), currentSetId, currentOrder);
        }

        wordSetMapper.updateWordSet(request, wordSet);
        return toResponse(wordSet);
    }

    @Override
    @Transactional(readOnly = true)
    public WordSetResponse getById(Long id) {
        WordSet wordSet = findActiveOrThrow(id);
        vocabularyAccessService.assertCanAccessWordSet(wordSet);
        return toResponse(wordSet);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<WordSetResponse> list(Long vocabularySetId, Pageable pageable) {
        vocabularyAccessService.assertCanAccessVocabularySetId(vocabularySetId);
        Page<WordSet> page = wordSetRepository.findByVocabularySetId(vocabularySetId, pageable);
        return PageResponse.of(page.map(this::toResponse));
    }

    @Override
    @Transactional
    public void delete(Long id) {
        WordSet wordSet = wordSetRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.WORD_SET_NOT_FOUND));

        if (vocabularyRepository.countByWordSetId(id) > 0) {
            throw new AppException(ErrorCode.WORD_SET_IN_USE);
        }

        wordSetRepository.delete(wordSet);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<WordSetResponse> listForAdmin(Long vocabularySetId, Pageable pageable) {
        Page<WordSet> page = wordSetRepository.findByVocabularySetId(vocabularySetId, pageable);
        return PageResponse.of(page.map(this::toResponse));
    }

    @Override
    @Transactional(readOnly = true)
    public WordSetResponse getByIdForAdmin(Long id) {
        WordSet wordSet = wordSetRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.WORD_SET_NOT_FOUND));
        return toResponse(wordSet);
    }

    private WordSet findActiveOrThrow(Long id) {
        return wordSetRepository.findById(id)
                .orElseThrow(() -> new AppException(ErrorCode.WORD_SET_NOT_FOUND));
    }

    private VocabularySet findActiveSetOrThrow(Long vocabularySetId) {
        return vocabularySetRepository.findById(vocabularySetId)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_SET_NOT_FOUND));
    }

    private WordSetResponse toResponse(WordSet wordSet) {
        long wordCount = vocabularyRepository.countByWordSetId(wordSet.getId());
        return wordSetMapper.toWordSetResponse(wordSet, wordCount);
    }


    private void ensureOrderAvailable(Long setId, Integer order, Long currentSetId, Integer currentOrder) {
        if (order == null) return;
        if (setId.equals(currentSetId) && order.equals(currentOrder)) return;
        if (wordSetRepository.existsByVocabularySetIdAndDisplayOrder(setId, order)) {
            throw new AppException(ErrorCode.WORD_SET_ALREADY_EXISTS);
        }
    }
}
