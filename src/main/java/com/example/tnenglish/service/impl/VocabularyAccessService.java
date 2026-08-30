package com.example.tnenglish.service.impl;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.entity.Vocabulary;
import com.example.tnenglish.entity.VocabularySet;
import com.example.tnenglish.entity.WordSet;
import com.example.tnenglish.enums.ErrorCode;
import com.example.tnenglish.enums.Plan;
import com.example.tnenglish.enums.Role;
import com.example.tnenglish.exception.AppException;
import com.example.tnenglish.repository.VocabularyRepository;
import com.example.tnenglish.repository.VocabularySetRepository;
import com.example.tnenglish.repository.WordSetRepository;
import com.example.tnenglish.util.CurrentUserProvider;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;


@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
@Transactional(readOnly = true)
public class VocabularyAccessService {

    VocabularySetRepository vocabularySetRepository;
    WordSetRepository wordSetRepository;
    VocabularyRepository vocabularyRepository;
    CurrentUserProvider currentUserProvider;

    public void assertCanAccessVocabularySetId(Long vocabularySetId) {
        VocabularySet vocabularySet = vocabularySetRepository.findByIdAndRevokedAtIsNull(vocabularySetId)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_SET_NOT_FOUND));
        assertCanAccessVocabularySet(vocabularySet);
    }

    public void assertCanAccessWordSetId(Long wordSetId) {
        WordSet wordSet = wordSetRepository.findByIdAndRevokedAtIsNull(wordSetId)
                .orElseThrow(() -> new AppException(ErrorCode.WORD_SET_NOT_FOUND));
        assertCanAccessWordSet(wordSet);
    }

    public void assertCanAccessVocabularyId(Long vocabularyId) {
        Vocabulary vocabulary = vocabularyRepository.findByIdAndRevokedAtIsNull(vocabularyId)
                .orElseThrow(() -> new AppException(ErrorCode.VOCABULARY_NOT_FOUND));
        assertCanAccessVocabulary(vocabulary);
    }

    public void assertCanAccessVocabulary(Vocabulary vocabulary) {
        if (vocabulary.getRevokedAt() != null) {
            throw new AppException(ErrorCode.VOCABULARY_NOT_FOUND);
        }

        WordSet wordSet = vocabulary.getWordSet();
        if (wordSet == null || wordSet.getRevokedAt() != null) {
            throw new AppException(ErrorCode.VOCABULARY_NOT_FOUND);
        }

        assertCanAccessVocabularySet(wordSet.getVocabularySet());
    }

    public void assertCanAccessWordSet(WordSet wordSet) {
        if (wordSet.getRevokedAt() != null) {
            throw new AppException(ErrorCode.WORD_SET_NOT_FOUND);
        }
        assertCanAccessVocabularySet(wordSet.getVocabularySet());
    }

    public void assertCanAccessVocabularySet(VocabularySet vocabularySet) {
        if (vocabularySet == null
                || vocabularySet.getRevokedAt() != null
                || !Boolean.TRUE.equals(vocabularySet.getIsPublished())) {
            throw new AppException(ErrorCode.VOCABULARY_SET_NOT_FOUND);
        }

        if (vocabularySet.getPlan() != Plan.PREMIUM) {
            return;
        }

        if (!currentUserHasPremiumAccess()) {
            throw new AppException(ErrorCode.FORBIDDEN);
        }
    }

    public boolean currentUserHasPremiumAccess() {
        User user = currentUserProvider.getCurrentUser();
        return user.getRole() == Role.ADMIN || user.hasActivePremium(Instant.now());
    }
}
