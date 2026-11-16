package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

/** Core word creation uses the parent version; generated IDs and answer metadata are server-owned. */
public record AdminWordCreateDraft(int expectedCollectionVersion, String word, String meaning) {
    public AdminWordCreateDraft validated() {
        if (expectedCollectionVersion < 1 || word == null || word.isBlank()
                || meaning == null || meaning.isBlank()) invalid();
        String normalizedWord = word.trim();
        String normalizedMeaning = meaning.trim();
        if (normalizedWord.length() > 100 || normalizedMeaning.length() > 255) invalid();
        return new AdminWordCreateDraft(expectedCollectionVersion, normalizedWord, normalizedMeaning);
    }

    private static void invalid() { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
}
