package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import java.util.List;

/** Bounded add-only core import. No matching/updating existing word IDs or generated answer metadata. */
public record AdminWordImportDraft(Integer expectedCollectionVersion, List<Row> rows, Boolean acknowledgeDuplicates) {
    public record Row(String word, String meaning) {}

    public AdminWordImportDraft validated() {
        if (expectedCollectionVersion == null || expectedCollectionVersion < 1
                || expectedCollectionVersion == Integer.MAX_VALUE || rows == null || rows.isEmpty() || rows.size() > 100) invalid();
        var normalized = new java.util.ArrayList<Row>();
        for (Row row : rows) {
            if (row == null) invalid();
            var core = new AdminWordCreateDraft(expectedCollectionVersion, row.word(), row.meaning()).validated();
            normalized.add(new Row(core.word(), core.meaning()));
        }
        return new AdminWordImportDraft(expectedCollectionVersion, List.copyOf(normalized), Boolean.TRUE.equals(acknowledgeDuplicates));
    }

    private static void invalid() { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
}
