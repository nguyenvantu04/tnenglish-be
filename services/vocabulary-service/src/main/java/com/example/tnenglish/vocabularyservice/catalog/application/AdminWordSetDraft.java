package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

/** Word sets share the parent collection version; no independent version column is assumed. */
public record AdminWordSetDraft(int expectedCollectionVersion, String name, String description) {
    public AdminWordSetDraft validated() {
        String title = name == null ? null : name.trim();
        String detail = description == null ? null : description.trim();
        if (expectedCollectionVersion < 1 || title == null || title.isBlank() || title.length() > 200
                || (detail != null && detail.length() > 500)) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return new AdminWordSetDraft(expectedCollectionVersion, title,
                detail == null || detail.isEmpty() ? null : detail);
    }
}
