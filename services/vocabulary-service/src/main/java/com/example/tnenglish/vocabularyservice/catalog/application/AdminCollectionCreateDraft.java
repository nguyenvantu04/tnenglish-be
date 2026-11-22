package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

/** Core collection creation; slug, version, ordering and publication are server-owned. */
public record AdminCollectionCreateDraft(String name, String description, String thumbnailUrl, String accessLevel, String level) {
    public AdminCollectionCreateDraft(String name, String description, String thumbnailUrl, String accessLevel) {
        this(name, description, thumbnailUrl, accessLevel, null);
    }

    public AdminCollectionCreateDraft validated() {
        if (name == null || name.isBlank() || !("FREE".equals(accessLevel) || "PREMIUM".equals(accessLevel))) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        AdminCollectionDraft metadata = new AdminCollectionDraft(1, name, description, thumbnailUrl, level).validated();
        return new AdminCollectionCreateDraft(metadata.name(), metadata.description(), metadata.thumbnailUrl(), accessLevel, metadata.level());
    }
}
