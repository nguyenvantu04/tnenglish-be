package com.example.tnenglish.vocabularyservice.reading.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.CreateReadingJobRequest;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.GradeReadingRequest;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;
import java.util.stream.IntStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class ReadingServiceTest {
    private final CatalogQueryService catalog = mock(CatalogQueryService.class);
    private final ReadingService service = new ReadingService(catalog);
    private final Learner owner = new Learner(true, "learner-1", false);

    @Test
    void capsRequestedBlankCountToAvailableWords() {
        pool(4);

        var exercise = service.createExercise(owner, new CreateReadingJobRequest(1L, 8, "A1"));

        assertThat(exercise.blanks()).hasSize(4);
        assertThat(exercise.wordBank()).hasSize(4).doesNotHaveDuplicates();
        for (var blank : exercise.blanks()) {
            assertThat(exercise.passage()).contains("[___" + blank.index() + "___]");
        }
    }

    @Test
    void keepsRequestedCountWhenEnoughWordsExist() {
        pool(8);

        var exercise = service.createExercise(owner, new CreateReadingJobRequest(1L, 4, "A1"));

        assertThat(exercise.blanks()).hasSize(4);
    }

    @Test
    void rejectsPoolsSmallerThanMinimum() {
        pool(3);

        assertThatThrownBy(() -> service.createExercise(owner, new CreateReadingJobRequest(1L, 8, "A1")))
                .isInstanceOf(AppException.class);
    }

    @Test
    void usesFallbackWhenExampleOnlyContainsTheWordAsASubstring() {
        WordResponse word = mock(WordResponse.class);
        when(word.id()).thenReturn(1L);
        when(word.word()).thenReturn("art");
        when(word.meaning()).thenReturn("nghệ thuật");
        when(word.wordSetId()).thenReturn(1L);
        when(word.exampleSentence()).thenReturn("They started early.");
        poolWithFocusWord(word);

        var exercise = service.createExercise(owner, new CreateReadingJobRequest(1L, 4, "A1"));
        var blank = exercise.blanks().stream().filter(item -> item.vocabularyId() == 1L).findFirst().orElseThrow();

        assertThat(exercise.passage()).contains("[___" + blank.index() + "___]");
        assertThat(exercise.passage()).doesNotContain("They started early.");
    }

    @Test
    void replacesCaseInsensitivePhrasesWithoutChangingTheExampleContext() {
        WordResponse word = mock(WordResponse.class);
        when(word.id()).thenReturn(1L);
        when(word.word()).thenReturn("take off");
        when(word.meaning()).thenReturn("cất cánh");
        when(word.wordSetId()).thenReturn(1L);
        when(word.exampleSentence()).thenReturn("Planes TAKE OFF here.");
        poolWithFocusWord(word);

        var exercise = service.createExercise(owner, new CreateReadingJobRequest(1L, 4, "A1"));
        var blank = exercise.blanks().stream().filter(item -> item.vocabularyId() == 1L).findFirst().orElseThrow();

        assertThat(exercise.passage()).contains("Planes  [___" + blank.index() + "___]  here.");
        assertThat(exercise.passage()).doesNotContain("TAKE OFF");
    }

    @Test
    void preservesOwnershipAndDoesNotCountRevealedAnswerAsCorrect() {
        pool(4);
        var exercise = service.createExercise(owner, new CreateReadingJobRequest(1L, 4, "A1"));
        var blank = exercise.blanks().getFirst();
        String expected = "word" + blank.vocabularyId();

        var grade = service.gradeExercise(owner, exercise.id(),
                new GradeReadingRequest(Map.of(blank.id(), expected), List.of(blank.id())));

        assertThat(grade.score()).isZero();
        assertThat(grade.results().getFirst().revealed()).isTrue();
        assertThat(grade.results().getFirst().correct()).isFalse();
        var stranger = new Learner(true, "learner-2", false);
        assertThatThrownBy(() -> service.getExercise(stranger, exercise.id())).isInstanceOf(AppException.class);
        assertThatThrownBy(() -> service.gradeExercise(stranger, exercise.id(),
                new GradeReadingRequest(Map.of(), List.of()))).isInstanceOf(AppException.class);
    }

    @Test
    void treatsNullAnswerAsUnansweredAndKeepsGradingDeterministic() {
        pool(4);
        var exercise = service.createExercise(owner, new CreateReadingJobRequest(1L, 4, "A1"));
        var blank = exercise.blanks().getFirst();
        Map<String, String> answers = new java.util.HashMap<>();
        answers.put(blank.id(), null);

        var request = new GradeReadingRequest(answers, List.of());
        var grade = service.gradeExercise(owner, exercise.id(), request);

        assertThat(grade.score()).isZero();
        assertThat(grade.total()).isEqualTo(4);
        assertThat(grade.results()).allSatisfy(result -> {
            assertThat(result.correct()).isFalse();
            assertThat(result.revealed()).isFalse();
            assertThat(result.userAnswer()).isEmpty();
        });
        assertThat(service.gradeExercise(owner, exercise.id(), request)).isEqualTo(grade);
        assertThat(service.getExercise(owner, exercise.id())).isEqualTo(exercise);
    }

    @Test
    void rejectsMissingGradeRequestWithoutLeakingExistenceOrChangingExercise() {
        pool(4);
        var exercise = service.createExercise(owner, new CreateReadingJobRequest(1L, 4, "A1"));

        assertThatThrownBy(() -> service.gradeExercise(owner, exercise.id(), null))
                .isInstanceOfSatisfying(AppException.class, error ->
                        assertThat(error.getErrorCode()).isEqualTo(VocabularyErrorCode.REQUEST_INVALID));
        assertThatThrownBy(() -> service.gradeExercise(new Learner(true, "stranger", false), exercise.id(), null))
                .isInstanceOfSatisfying(AppException.class, error ->
                        assertThat(error.getErrorCode()).isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        assertThatThrownBy(() -> service.gradeExercise(new Learner(false, null, false), exercise.id(), null))
                .isInstanceOfSatisfying(AppException.class, error ->
                        assertThat(error.getErrorCode()).isEqualTo(VocabularyErrorCode.AUTH_REQUIRED));
        assertThat(service.getExercise(owner, exercise.id())).isEqualTo(exercise);
        var grade = service.gradeExercise(owner, exercise.id(), new GradeReadingRequest(Map.of(), List.of()));
        assertThat(grade.score()).isZero();
        assertThat(grade.results()).hasSize(4);
    }

    private void poolWithFocusWord(WordResponse focus) {
        List<WordResponse> words = new java.util.ArrayList<>();
        words.add(focus);
        for (int i = 2; i <= 4; i++) {
            WordResponse word = mock(WordResponse.class);
            when(word.id()).thenReturn((long) i);
            when(word.word()).thenReturn("word" + i);
            when(word.meaning()).thenReturn("nghĩa " + i);
            when(word.wordSetId()).thenReturn(1L);
            words.add(word);
        }
        when(catalog.listWords(1L, null, null, 0, 50, false))
                .thenReturn(new PageResponse<>(words, 0, 50, words.size(), 1, false, false));
    }

    private void pool(int size) {
        List<WordResponse> words = IntStream.rangeClosed(1, size).mapToObj(i -> {
            WordResponse word = mock(WordResponse.class);
            when(word.id()).thenReturn((long) i);
            when(word.word()).thenReturn("word" + i);
            when(word.meaning()).thenReturn("nghĩa " + i);
            when(word.wordSetId()).thenReturn(1L);
            return word;
        }).toList();
        when(catalog.listWords(1L, null, null, 0, 50, false))
                .thenReturn(new PageResponse<>(words, 0, 50, size, 1, false, false));
    }
}
