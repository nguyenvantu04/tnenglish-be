package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

import java.net.URI;

/** Full editable word projection; objective answer/cloze metadata remains server-owned. */
public record AdminContentDraft(
        int expectedVersion, String word, String meaning, String pronunciation,
        String exampleSentence, String audioUrl, String imageUrl, String partOfSpeech,
        String level, String pronunciationUs, String pronunciationUk, String audioUsUrl,
        String audioUkUrl, String exampleTranslation, String exampleAudioUrl, String definitionEn) {

    public AdminContentDraft validated() {
        if (expectedVersion < 1) invalid();
        return new AdminContentDraft(expectedVersion,
                text(word, 100, true), text(meaning, 255, true), text(pronunciation, 255, false),
                text(exampleSentence, 1000, false), media(audioUrl), media(imageUrl),
                text(partOfSpeech, 20, false), text(level, 20, false),
                text(pronunciationUs, 255, false), text(pronunciationUk, 255, false),
                media(audioUsUrl), media(audioUkUrl), text(exampleTranslation, 1000, false),
                media(exampleAudioUrl), text(definitionEn, 1000, false));
    }

    private static String text(String value, int max, boolean required) {
        String result = value == null ? null : value.trim();
        if (result != null && result.isEmpty()) result = null;
        if ((required && result == null) || (result != null && result.length() > max)) invalid();
        return result;
    }

    private static String media(String value) {
        String result = text(value, 500, false);
        if (result == null) return null;
        try {
            URI uri = URI.create(result);
            if (!("https".equalsIgnoreCase(uri.getScheme()) || "http".equalsIgnoreCase(uri.getScheme()))
                    || uri.getHost() == null || uri.getUserInfo() != null) invalid();
        } catch (IllegalArgumentException ex) {
            invalid();
        }
        return result;
    }

    private static void invalid() {
        throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
    }
}
