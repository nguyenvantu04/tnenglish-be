package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

/** Word creation uses the parent version; generated IDs and answer metadata remain server-owned. */
public record AdminWordCreateDraft(int expectedCollectionVersion, String word, String meaning,
        String pronunciation, String exampleSentence, String audioUrl, String imageUrl, String partOfSpeech, String level, String pronunciationUs, String pronunciationUk, String audioUsUrl, String audioUkUrl, String exampleTranslation, String exampleAudioUrl, String definitionEn) {
    /** Retains the core-only contract used by CSV imports and existing callers. */
    public AdminWordCreateDraft(int expectedCollectionVersion, String word, String meaning) {
        this(expectedCollectionVersion, word, meaning, null, null, null, null, null, null, null, null, null, null, null, null, null);
    }

    public AdminWordCreateDraft validated() {
        if (expectedCollectionVersion < 1) invalid();
        AdminContentDraft content = new AdminContentDraft(1, word, meaning,
                pronunciation, exampleSentence, audioUrl, imageUrl, partOfSpeech, level, pronunciationUs, pronunciationUk, audioUsUrl, audioUkUrl, exampleTranslation, exampleAudioUrl, definitionEn).validated();
        return new AdminWordCreateDraft(expectedCollectionVersion, content.word(), content.meaning(),
                content.pronunciation(), content.exampleSentence(), content.audioUrl(), content.imageUrl(), content.partOfSpeech(), content.level(), content.pronunciationUs(), content.pronunciationUk(), content.audioUsUrl(), content.audioUkUrl(), content.exampleTranslation(), content.exampleAudioUrl(), content.definitionEn());
    }

    private static void invalid() { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
}
