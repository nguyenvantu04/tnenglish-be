package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

/** Explicit replacement of the set's optional CEFR level; does not change word levels or grouping. */
public record AdminWordSetLevelDraft(Integer expectedCollectionVersion, String cefrLevel) {
    public AdminWordSetLevelDraft validated() {
        String level = cefrLevel == null ? null : cefrLevel.trim();
        if (level != null && level.isEmpty()) level = null;
        if (expectedCollectionVersion == null || expectedCollectionVersion < 1
                || expectedCollectionVersion == Integer.MAX_VALUE
                || (level != null && !java.util.Set.of("A1", "A2", "B1", "B2", "C1", "C2").contains(level))) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return new AdminWordSetLevelDraft(expectedCollectionVersion, level);
    }
}
