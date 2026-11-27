package com.example.tnenglish.vocabularyservice.wordlist.domain;

import java.time.Instant;
import java.util.Set;

/** Một mục trong sổ từ cá nhân (My Wordlist). */
public record SavedWord(
        Long id,
        String userId,
        String word,
        String wordNormalized,
        String meaning,
        String pronunciation,
        String partOfSpeech,
        String audioUrl,
        String note,
        String contextSentence,
        String source,
        String sourceRef,
        Long vocabularyId,
        boolean mastered,
        int reviewCount,
        int correctStreak,
        Instant lastReviewedAt,
        Instant createdAt,
        Instant updatedAt,
        String imageUrl) {

    /** Giữ tương thích các caller cũ; dữ liệu ảnh là bổ sung. */
    public SavedWord(Long id, String userId, String word, String wordNormalized, String meaning,
                     String pronunciation, String partOfSpeech, String audioUrl, String note,
                     String contextSentence, String source, String sourceRef, Long vocabularyId,
                     boolean mastered, int reviewCount, int correctStreak, Instant lastReviewedAt,
                     Instant createdAt, Instant updatedAt) {
        this(id, userId, word, wordNormalized, meaning, pronunciation, partOfSpeech, audioUrl, note,
                contextSentence, source, sourceRef, vocabularyId, mastered, reviewCount, correctStreak,
                lastReviewedAt, createdAt, updatedAt, null);
    }

    public SavedWord withMediaAndContext(String image, String context, Instant now) {
        return new SavedWord(id, userId, word, wordNormalized, meaning, pronunciation, partOfSpeech,
                audioUrl, note, context, source, sourceRef, vocabularyId, mastered, reviewCount,
                correctStreak, lastReviewedAt, createdAt, now, image);
    }

    /** Nguồn hợp lệ, khớp CHECK constraint CK_usw_source của 032. */
    public static final Set<String> SOURCES =
            Set.of("MANUAL", "DICTATION", "SHADOWING", "READING", "VOCABULARY", "SPEAKING", "OTHER");

    /** Trả lời đúng liên tiếp bao nhiêu lần thì coi là đã thuộc. */
    public static final int MASTERY_STREAK = 3;

    public SavedWord withId(Long newId) {
        return new SavedWord(newId, userId, word, wordNormalized, meaning, pronunciation, partOfSpeech, audioUrl,
                note, contextSentence, source, sourceRef, vocabularyId, mastered, reviewCount, correctStreak,
                lastReviewedAt, createdAt, updatedAt, imageUrl);
    }

    public SavedWord withDetails(String newMeaning, String newPronunciation, String newPartOfSpeech,
                                 String newNote, boolean newMastered, Instant now) {
        return new SavedWord(id, userId, word, wordNormalized, newMeaning, newPronunciation, newPartOfSpeech,
                audioUrl, newNote, contextSentence, source, sourceRef, vocabularyId, newMastered, reviewCount,
                mastered && !newMastered ? 0 : correctStreak, lastReviewedAt, createdAt, now, imageUrl);
    }

    public SavedWord withContextIfMissing(String newContext, String newSource, String newSourceRef, Instant now) {
        if (contextSentence != null && !contextSentence.isBlank()) {
            return this;
        }
        if (newContext == null || newContext.isBlank()) {
            return this;
        }
        return new SavedWord(id, userId, word, wordNormalized, meaning, pronunciation, partOfSpeech, audioUrl,
                note, newContext, newSource, newSourceRef, vocabularyId, mastered, reviewCount, correctStreak,
                lastReviewedAt, createdAt, now, imageUrl);
    }

    /** Ghi nhận một lượt ôn: đúng tăng chuỗi, sai reset chuỗi và bỏ cờ đã thuộc. */
    public SavedWord reviewed(boolean correct, Instant now) {
        int streak = correct ? correctStreak + 1 : 0;
        boolean nowMastered = correct ? (mastered || streak >= MASTERY_STREAK) : false;
        return new SavedWord(id, userId, word, wordNormalized, meaning, pronunciation, partOfSpeech, audioUrl,
                note, contextSentence, source, sourceRef, vocabularyId, nowMastered, reviewCount + 1, streak,
                now, createdAt, now, imageUrl);
    }
}
