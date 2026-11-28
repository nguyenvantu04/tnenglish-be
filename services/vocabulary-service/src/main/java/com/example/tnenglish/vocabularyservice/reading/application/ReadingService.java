package com.example.tnenglish.vocabularyservice.reading.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.BlankDto;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.BlankResultDto;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.CreateReadingJobRequest;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.GradeReadingRequest;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.GradeReadingResponse;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.ReadingExerciseResponse;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Pattern;

@Service
public class ReadingService {

    private final CatalogQueryService catalog;
    private final Map<String, StoredExercise> exerciseStore = new ConcurrentHashMap<>();

    public ReadingService(CatalogQueryService catalog) {
        this.catalog = catalog;
    }

    public ReadingExerciseResponse createExercise(Learner learner, CreateReadingJobRequest request) {
        if (!learner.authenticated()) {
            throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        }
        if (request == null || request.wordSetId() == null || request.wordSetId() <= 0) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }

        PageResponse<WordResponse> page = catalog.listWords(request.wordSetId(), null, null, 0, 50, false);
        List<WordResponse> words = page.items();
        if (words == null || words.size() < 4) {
            throw new AppException(VocabularyErrorCode.INSUFFICIENT_ELIGIBLE_WORDS);
        }

        int requestedCount = request.targetCount() != null ? Math.min(Math.max(request.targetCount(), 4), 8) : 8;
        int targetCount = Math.min(requestedCount, words.size());
        List<WordResponse> selected = new ArrayList<>(words);
        Collections.shuffle(selected);
        selected = selected.subList(0, targetCount);

        String id = UUID.randomUUID().toString();
        List<BlankDto> publicBlanks = new ArrayList<>();
        Map<String, String> answerKey = new HashMap<>();
        List<String> sentences = new ArrayList<>();
        List<String> bank = new ArrayList<>();

        int index = 1;
        for (WordResponse w : selected) {
            String blankId = "blank_" + index;
            publicBlanks.add(new BlankDto(blankId, index, w.id(), w.meaning()));
            answerKey.put(blankId, w.word());
            bank.add(w.word());

            String sentence;
            if (w.exampleSentence() != null && !w.exampleSentence().isBlank() && containsWord(w.exampleSentence(), w.word())) {
                String pattern = "(?i)\\b" + Pattern.quote(w.word().trim()) + "\\b";
                sentence = w.exampleSentence().replaceAll(pattern, " [___" + index + "___] ");
            } else {
                sentence = "In this context, we need to remember the word [___" + index + "___] which means '" + w.meaning() + "'.";
            }
            sentences.add(sentence);
            index++;
        }

        Collections.shuffle(bank);
        String passage = String.join(" ", sentences);
        // Assembling example sentences does not establish the passage's CEFR level.
        // Do not accept a client-supplied label or silently claim B1.
        String cefr = null;
        String title = "Story Practice: " + selected.get(0).wordSetId();
        String topic = "VOCABULARY CONTEXT READING";

        StoredExercise stored = new StoredExercise(id, learner.userId(), title, topic, cefr, passage, publicBlanks, answerKey, bank);
        exerciseStore.put(id, stored);

        return new ReadingExerciseResponse(id, title, topic, cefr, passage, publicBlanks, bank, "READY");
    }

    public ReadingExerciseResponse getExercise(Learner learner, String id) {
        if (!learner.authenticated()) {
            throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        }
        StoredExercise stored = exerciseStore.get(id);
        if (stored == null || !learner.userId().equals(stored.userId)) {
            throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        }
        return new ReadingExerciseResponse(
                stored.id, stored.title, stored.topic, stored.cefrLevel, stored.passage, stored.publicBlanks, stored.bank, "READY");
    }

    public GradeReadingResponse gradeExercise(Learner learner, String id, GradeReadingRequest request) {
        if (!learner.authenticated()) {
            throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        }
        StoredExercise stored = exerciseStore.get(id);
        if (stored == null || !learner.userId().equals(stored.userId)) {
            throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        }

        if (request == null) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        Map<String, String> userAnswers = request.answers() != null ? request.answers() : Map.of();
        List<String> revealed = request.revealedBlankIds() != null ? request.revealedBlankIds() : List.of();

        int correctCount = 0;
        List<BlankResultDto> results = new ArrayList<>();

        for (BlankDto blank : stored.publicBlanks) {
            String expected = stored.answerKey.get(blank.id());
            String answer = userAnswers.get(blank.id());
            String submitted = answer != null ? answer.trim() : "";
            boolean isRevealed = revealed.contains(blank.id());
            boolean isCorrect = !isRevealed && SessionEngine.isAnswerMatch(submitted, expected);

            if (isCorrect) {
                correctCount++;
            }
            results.add(new BlankResultDto(blank.id(), isCorrect, isRevealed, expected, submitted));
        }

        int total = stored.publicBlanks.size();
        int accuracy = total > 0 ? (int) Math.round(((double) correctCount / total) * 100) : 0;

        return new GradeReadingResponse(id, correctCount, total, accuracy, results);
    }

    private static boolean containsWord(String sentence, String word) {
        if (sentence == null || word == null || word.isBlank()) return false;
        return Pattern.compile("(?i)\\b" + Pattern.quote(word.trim()) + "\\b")
                .matcher(sentence).find();
    }

    private record StoredExercise(
            String id,
            String userId,
            String title,
            String topic,
            String cefrLevel,
            String passage,
            List<BlankDto> publicBlanks,
            Map<String, String> answerKey,
            List<String> bank) {
    }
}
