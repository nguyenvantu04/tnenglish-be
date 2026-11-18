package com.example.tnenglish.vocabularyservice.wordlist.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.CatalogHint;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.PageSlice;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;
import com.example.tnenglish.vocabularyservice.wordlist.domain.WordNormalizer;
import org.springframework.stereotype.Service;

import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Optional;

/** Nghiệp vụ sổ từ cá nhân. Mọi thao tác giới hạn theo userId trong JWT. */
@Service
public class WordlistService {
    /** Trần số từ mỗi người học để tránh lạm dụng bộ nhớ. */
    public static final int MAX_WORDS_PER_USER = 5000;
    public static final int MAX_PRACTICE = 30;

    private final SavedWordStore store;
    private final VocabularyWriteGate writeGate;
    private final Clock clock;

    public WordlistService(SavedWordStore store, VocabularyWriteGate writeGate, Clock clock) {
        this.store = store;
        this.writeGate = writeGate;
        this.clock = clock;
    }

    public record SaveCommand(
            String word,
            String meaning,
            String pronunciation,
            String partOfSpeech,
            String note,
            String contextSentence,
            String source,
            String sourceRef) {
    }

    public record UpdateCommand(String meaning, String pronunciation, String partOfSpeech, String note, Boolean mastered) {
    }

    public record SaveResult(SavedWord word, boolean created) {
    }

    public record Counts(long total, long learning, long mastered) {
    }

    public record LookupResult(String word, boolean saved, Long savedId, CatalogHint catalog) {
    }

    public PageResponse<SavedWord> list(Learner learner, String keyword, String status, String source, String sort,
                                        PageBounds bounds) {
        String userId = requireUser(learner);
        Boolean mastered = parseStatus(status);
        String sourceFilter = source == null || source.isBlank() || "ALL".equalsIgnoreCase(source)
                ? null
                : parseSource(source);
        String trimmedKeyword = keyword == null || keyword.isBlank() ? null : keyword.strip();
        if (trimmedKeyword != null && trimmedKeyword.length() > 100) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        PageSlice slice = store.search(userId, trimmedKeyword, mastered, sourceFilter,
                "ALPHABETICAL".equalsIgnoreCase(sort), bounds);
        return PageResponse.of(slice.items(), bounds, slice.totalElements());
    }

    public Counts counts(Learner learner) {
        if (!learner.authenticated()) {
            return new Counts(0, 0, 0);
        }
        long total = store.count(learner.userId(), null);
        long mastered = store.count(learner.userId(), true);
        return new Counts(total, total - mastered, mastered);
    }

    public LookupResult lookup(Learner learner, String rawWord) {
        String userId = requireUser(learner);
        String display = WordNormalizer.display(rawWord);
        if (display.isEmpty() || display.length() > WordNormalizer.MAX_LENGTH) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        String normalized = display.toLowerCase(Locale.ROOT);
        Optional<SavedWord> existing = store.findByNormalized(userId, normalized);
        CatalogHint hint = store.lookupCatalog(normalized).orElse(null);
        return new LookupResult(display, existing.isPresent(), existing.map(SavedWord::id).orElse(null), hint);
    }

    /**
     * Lưu từ. Idempotent theo (user, từ chuẩn hoá): lưu lại cùng từ trả về bản ghi cũ (created=false),
     * chỉ bổ sung nghĩa/ghi chú/ngữ cảnh còn trống, không ghi đè dữ liệu người học đã sửa.
     */
    public SaveResult save(Learner learner, SaveCommand command) {
        String userId = requireUser(learner);
        writeGate.assertEnabled();
        String display = WordNormalizer.display(command.word());
        if (display.isEmpty() || display.length() > WordNormalizer.MAX_LENGTH) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        String normalized = display.toLowerCase(Locale.ROOT);
        String source = command.source() == null || command.source().isBlank() ? "MANUAL" : parseSource(command.source());
        String meaning = clean(command.meaning(), 500);
        String pronunciation = clean(command.pronunciation(), 255);
        String partOfSpeech = clean(command.partOfSpeech(), 20);
        String note = clean(command.note(), 1000);
        String context = clean(command.contextSentence(), 1000);
        String sourceRef = clean(command.sourceRef(), 200);
        Instant now = clock.instant();

        Optional<SavedWord> existing = store.findByNormalized(userId, normalized);
        if (existing.isPresent()) {
            SavedWord current = existing.get();
            SavedWord merged = current.withDetails(
                    firstNonBlank(current.meaning(), meaning),
                    firstNonBlank(current.pronunciation(), pronunciation),
                    firstNonBlank(current.partOfSpeech(), partOfSpeech),
                    firstNonBlank(current.note(), note),
                    current.mastered(),
                    current.updatedAt());
            merged = merged.withContextIfMissing(context, source, sourceRef, now);
            if (!merged.equals(current)) {
                merged = store.save(merged);
            }
            return new SaveResult(merged, false);
        }

        if (store.count(userId, null) >= MAX_WORDS_PER_USER) {
            throw new AppException(VocabularyErrorCode.WORDLIST_FULL);
        }

        CatalogHint hint = store.lookupCatalog(normalized).orElse(null);
        SavedWord created = new SavedWord(
                null,
                userId,
                display,
                normalized,
                firstNonBlank(meaning, hint == null ? null : hint.meaning()),
                firstNonBlank(pronunciation, hint == null ? null : hint.pronunciation()),
                firstNonBlank(partOfSpeech, hint == null ? null : hint.partOfSpeech()),
                hint == null ? null : hint.audioUrl(),
                note,
                context,
                source,
                sourceRef,
                hint == null ? null : hint.vocabularyId(),
                false,
                0,
                0,
                null,
                now,
                now);
        return new SaveResult(store.save(created), true);
    }

    public SavedWord update(Learner learner, long id, UpdateCommand command) {
        String userId = requireUser(learner);
        writeGate.assertEnabled();
        SavedWord current = store.find(userId, id)
                .orElseThrow(() -> new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        SavedWord updated = current.withDetails(
                command.meaning() == null ? current.meaning() : clean(command.meaning(), 500),
                command.pronunciation() == null ? current.pronunciation() : clean(command.pronunciation(), 255),
                command.partOfSpeech() == null ? current.partOfSpeech() : clean(command.partOfSpeech(), 20),
                command.note() == null ? current.note() : clean(command.note(), 1000),
                command.mastered() == null ? current.mastered() : command.mastered(),
                clock.instant());
        return store.save(updated);
    }

    public void delete(Learner learner, long id) {
        String userId = requireUser(learner);
        writeGate.assertEnabled();
        if (!store.delete(userId, id)) {
            throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        }
    }

    public List<SavedWord> practice(Learner learner, Integer limit) {
        String userId = requireUser(learner);
        int resolved = limit == null ? 10 : limit;
        if (resolved < 1 || resolved > MAX_PRACTICE) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return store.practiceCandidates(userId, resolved);
    }

    public SavedWord review(Learner learner, long id, boolean correct) {
        String userId = requireUser(learner);
        writeGate.assertEnabled();
        SavedWord current = store.find(userId, id)
                .orElseThrow(() -> new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        return store.save(current.reviewed(correct, clock.instant()));
    }

    private static String requireUser(Learner learner) {
        if (learner == null || !learner.authenticated() || learner.userId() == null) {
            throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        }
        return learner.userId();
    }

    private static Boolean parseStatus(String status) {
        if (status == null || status.isBlank() || "ALL".equalsIgnoreCase(status)) {
            return null;
        }
        return switch (status.toUpperCase(Locale.ROOT)) {
            case "MASTERED" -> true;
            case "LEARNING" -> false;
            default -> throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        };
    }

    private static String parseSource(String source) {
        String upper = source.strip().toUpperCase(Locale.ROOT);
        if (!SavedWord.SOURCES.contains(upper)) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return upper;
    }

    /** Trim, rỗng → null, quá dài → 422 (không cắt ngầm dữ liệu người học). */
    private static String clean(String value, int max) {
        if (value == null) {
            return null;
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (trimmed.length() > max) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        return trimmed;
    }

    private static String firstNonBlank(String first, String second) {
        return first != null && !first.isBlank() ? first : second;
    }
}
