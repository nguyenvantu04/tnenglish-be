package com.example.tnenglish.vocabularyservice.wordlist;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.CatalogHint;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.SaveCommand;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.SaveResult;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.UpdateCommand;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;
import com.example.tnenglish.vocabularyservice.wordlist.domain.WordNormalizer;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class WordlistServiceTest {
    private static final Learner ALICE = new Learner(true, "alice", false);
    private static final Learner BOB = new Learner(true, "bob", false);

    private InMemorySavedWordStore store;
    private WordlistService service;

    @BeforeEach
    void setUp() {
        store = new InMemorySavedWordStore();
        service = new WordlistService(store, new VocabularyWriteGate(true),
                Clock.fixed(Instant.parse("2026-11-18T10:00:00Z"), ZoneOffset.UTC));
    }

    @Test
    void normalizerStripsEdgePunctuationAndKeepsInnerApostrophe() {
        assertThat(WordNormalizer.display("  “Hello,  world!” ")).isEqualTo("Hello, world");
        assertThat(WordNormalizer.normalize("Don’t")).isEqualTo("don't");
        assertThat(WordNormalizer.normalize("well-known.")).isEqualTo("well-known");
        assertThat(WordNormalizer.display("...")).isEmpty();
    }

    @Test
    void saveIsIdempotentPerUserAndFillsOnlyMissingFields() {
        SaveResult first = service.save(ALICE, cmd("Ambiguous,", null, "Nghe ở bài 3", "DICTATION"));
        assertThat(first.created()).isTrue();
        assertThat(first.word().word()).isEqualTo("Ambiguous");
        assertThat(first.word().source()).isEqualTo("DICTATION");

        SaveResult second = service.save(ALICE, cmd("ambiguous", "mơ hồ", "khác", "READING"));
        assertThat(second.created()).isFalse();
        assertThat(second.word().id()).isEqualTo(first.word().id());
        assertThat(second.word().meaning()).isEqualTo("mơ hồ");
        // Ngữ cảnh đã có thì giữ nguyên, không ghi đè.
        assertThat(second.word().contextSentence()).isEqualTo("Nghe ở bài 3");
        assertThat(second.word().source()).isEqualTo("DICTATION");

        // Người khác lưu cùng từ là bản ghi riêng.
        assertThat(service.save(BOB, cmd("ambiguous", null, null, null)).created()).isTrue();
        assertThat(service.counts(ALICE).total()).isEqualTo(1);
    }

    @Test
    void saveUsesCatalogHintWhenMeaningMissing() {
        store.putCatalog("apple", new CatalogHint(42L, "quả táo", "/ˈæp.əl/", "noun", "https://cdn/apple.mp3"));
        SavedWord saved = service.save(ALICE, cmd("Apple", null, null, null)).word();
        assertThat(saved.meaning()).isEqualTo("quả táo");
        assertThat(saved.vocabularyId()).isEqualTo(42L);
        assertThat(saved.audioUrl()).isEqualTo("https://cdn/apple.mp3");
        assertThat(saved.source()).isEqualTo("MANUAL");
    }

    @Test
    void rejectsInvalidInputAndAnonymous() {
        assertThatThrownBy(() -> service.save(ALICE, cmd("  !!  ", null, null, null)))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.save(ALICE, cmd("word", null, null, "HACK")))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.save(Learner.anonymous(), cmd("word", null, null, null)))
                .isInstanceOf(AppException.class);
        assertThat(service.counts(Learner.anonymous()).total()).isZero();
    }

    @Test
    void writesRespectGate() {
        WordlistService closed = new WordlistService(store, new VocabularyWriteGate(false), Clock.systemUTC());
        assertThatThrownBy(() -> closed.save(ALICE, cmd("word", null, null, null)))
                .isInstanceOf(AppException.class);
    }

    @Test
    void userCannotTouchAnotherUsersWord() {
        long id = service.save(ALICE, cmd("private", null, null, null)).word().id();
        assertThatThrownBy(() -> service.delete(BOB, id)).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.update(BOB, id, new UpdateCommand("x", null, null, null, null)))
                .isInstanceOf(AppException.class);
        assertThat(service.counts(ALICE).total()).isEqualTo(1);
        service.delete(ALICE, id);
        assertThat(service.counts(ALICE).total()).isZero();
    }

    @Test
    void listFiltersByKeywordStatusAndSource() {
        service.save(ALICE, cmd("bright", "sáng", null, "READING"));
        long id = service.save(ALICE, cmd("apple", "táo", null, "MANUAL")).word().id();
        service.update(ALICE, id, new UpdateCommand(null, null, null, "ghi chú", true));

        assertThat(service.list(ALICE, "táo", null, null, null, PageBounds.parse(0, 20)).totalElements()).isEqualTo(1);
        assertThat(service.list(ALICE, null, "MASTERED", null, null, PageBounds.parse(0, 20)).items())
                .extracting(SavedWord::word).containsExactly("apple");
        assertThat(service.list(ALICE, null, "LEARNING", "READING", null, PageBounds.parse(0, 20)).items())
                .extracting(SavedWord::word).containsExactly("bright");
        assertThat(service.list(ALICE, null, null, null, "ALPHABETICAL", PageBounds.parse(0, 20)).items())
                .extracting(SavedWord::word).containsExactly("apple", "bright");
        assertThatThrownBy(() -> service.list(ALICE, null, "BAD", null, null, PageBounds.parse(0, 20)))
                .isInstanceOf(AppException.class);
    }

    @Test
    void reviewStreakMarksMasteredAndWrongAnswerResets() {
        long id = service.save(ALICE, cmd("resilient", "kiên cường", null, null)).word().id();
        service.review(ALICE, id, true);
        service.review(ALICE, id, true);
        SavedWord wrong = service.review(ALICE, id, false);
        assertThat(wrong.correctStreak()).isZero();
        assertThat(wrong.mastered()).isFalse();
        for (int i = 0; i < SavedWord.MASTERY_STREAK; i++) {
            service.review(ALICE, id, true);
        }
        SavedWord mastered = store.find("alice", id).orElseThrow();
        assertThat(mastered.mastered()).isTrue();
        assertThat(mastered.reviewCount()).isEqualTo(3 + SavedWord.MASTERY_STREAK);
        assertThat(service.practice(ALICE, 10)).isEmpty();
        assertThatThrownBy(() -> service.practice(ALICE, 0)).isInstanceOf(AppException.class);
    }

    @Test
    void lookupReportsSavedState() {
        long id = service.save(ALICE, cmd("Cat", null, null, null)).word().id();
        WordlistService.LookupResult result = service.lookup(ALICE, " cat. ");
        assertThat(result.saved()).isTrue();
        assertThat(result.savedId()).isEqualTo(id);
        assertThat(service.lookup(BOB, "cat").saved()).isFalse();
    }

    private static SaveCommand cmd(String word, String meaning, String context, String source) {
        return new SaveCommand(word, meaning, null, null, null, context, source, null);
    }
}
