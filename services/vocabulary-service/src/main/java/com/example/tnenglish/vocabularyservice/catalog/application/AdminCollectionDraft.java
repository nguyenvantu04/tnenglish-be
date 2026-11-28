package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

import java.net.URI;

/** Presentation-only collection edit; route, access, publication and grouping are not editable here. */
public record AdminCollectionDraft(int expectedVersion, String name, String description, String thumbnailUrl, String level) {
    public AdminCollectionDraft(int expectedVersion, String name, String description, String thumbnailUrl) {
        this(expectedVersion, name, description, thumbnailUrl, null);
    }

    public AdminCollectionDraft validated() {
        if (expectedVersion < 1) invalid();
        String title = text(name, 200);
        if (title == null) invalid();
        String image = text(thumbnailUrl, 500);
        if (image != null) {
            try {
                URI uri = URI.create(image);
                if (!("http".equalsIgnoreCase(uri.getScheme()) || "https".equalsIgnoreCase(uri.getScheme()))
                        || uri.getHost() == null || uri.getUserInfo() != null) invalid();
            } catch (IllegalArgumentException ex) { invalid(); }
        }
        String lvl = text(level, 10);
        if (lvl == null) lvl = "UNKNOWN";
        if (lvl != null) {
            lvl = lvl.toUpperCase(java.util.Locale.ROOT);
            if (!java.util.Set.of("A1", "A2", "B1", "B2", "C1", "C2", "MULTI", "UNKNOWN", "NON_CEFR").contains(lvl)) invalid();
        }
        return new AdminCollectionDraft(expectedVersion, title, text(description, 1000), image, lvl);
    }

    private static String text(String value, int max) {
        String result = value == null ? null : value.trim();
        if (result != null && result.isEmpty()) result = null;
        if (result != null && result.length() > max) invalid();
        return result;
    }

    private static void invalid() { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
}
