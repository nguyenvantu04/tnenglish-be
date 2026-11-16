package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

/** Null group fields restore automatic learner grouping, not forced ungrouped placement. */
public record AdminWordSetGroupDraft(Integer expectedCollectionVersion, String groupKey,
        String groupLabel, Integer groupSortOrder) {
    public AdminWordSetGroupDraft validated() {
        String key = groupKey == null ? null : groupKey.trim();
        String label = groupLabel == null ? null : groupLabel.trim();
        if (key != null && key.isEmpty()) key = null;
        if (label != null && label.isEmpty()) label = null;
        if (expectedCollectionVersion == null || expectedCollectionVersion < 1
                || expectedCollectionVersion == Integer.MAX_VALUE
                || (key == null && (label != null || groupSortOrder != null))
                || (key != null && (key.length() > 80 || key.isBlank() || key.equals("missing")
                    || key.startsWith("cefr:") || key.startsWith("topic:")
                    || label == null || label.isBlank() || label.length() > 120))) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return new AdminWordSetGroupDraft(expectedCollectionVersion, key, label, groupSortOrder);
    }
}
