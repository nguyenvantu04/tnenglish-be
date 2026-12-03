package com.example.tnenglish.vocabularyservice.wordlist.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.CatalogHint;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.DictionaryEntry;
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
    public static final int MAX_PRACTICE = 50;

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
            String sourceRef,
            String imageUrl) {
        public SaveCommand(String word, String meaning, String pronunciation, String partOfSpeech,
                           String note, String contextSentence, String source, String sourceRef) {
            this(word, meaning, pronunciation, partOfSpeech, note, contextSentence, source, sourceRef, null);
        }
    }

    public record UpdateCommand(String meaning, String pronunciation, String partOfSpeech, String note,
                                Boolean mastered, String contextSentence, String imageUrl, boolean replaceImage) {
        public UpdateCommand(String meaning, String pronunciation, String partOfSpeech, String note, Boolean mastered) {
            this(meaning, pronunciation, partOfSpeech, note, mastered, null, null, false);
        }
    }

    public record SaveResult(SavedWord word, boolean created) {
    }

    public record BatchImportItem(
            String word,
            String meaning,
            String pronunciation,
            String partOfSpeech,
            String note,
            String contextSentence,
            String imageUrl) {
        public BatchImportItem(String word, String meaning, String pronunciation, String partOfSpeech,
                               String note, String contextSentence) {
            this(word, meaning, pronunciation, partOfSpeech, note, contextSentence, null);
        }
    }

    public record BatchImportResult(
            int totalProcessed,
            int createdCount,
            int updatedCount,
            int skippedCount,
            List<SavedWord> savedWords) {
    }

    public record Counts(long total, long learning, long mastered) {
    }

    public record LookupResult(
            String word,
            boolean saved,
            Long savedId,
            CatalogHint catalog,
            SavedWord savedWord,
            DictionaryEntry dictionaryEntry) {
        public LookupResult(String word, boolean saved, Long savedId, CatalogHint catalog) {
            this(word, saved, savedId, catalog, null, null);
        }
    }

    public record DictionarySearchResult(
            String query,
            List<SavedWord> personal,
            List<DictionaryEntry> system) {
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
        DictionaryEntry entry = store.lookupCatalogEntry(normalized).orElse(null);
        CatalogHint hint = entry != null
                ? new CatalogHint(entry.vocabularyId(), entry.meaning(), entry.pronunciation(), entry.partOfSpeech(),
                        entry.audioUrl(), entry.imageUrl(), entry.exampleSentence())
                : store.lookupCatalog(normalized).orElse(null);
        return new LookupResult(
                display,
                existing.isPresent(),
                existing.map(SavedWord::id).orElse(null),
                hint,
                existing.orElse(null),
                entry);
    }

    /**
     * Tra gộp Từ điển hệ thống (catalog đã xuất bản) và Sổ từ cá nhân (nếu đã đăng nhập).
     * Khách chưa đăng nhập vẫn tra được catalog hệ thống với danh sách cá nhân rỗng.
     */
    public DictionarySearchResult searchDictionary(Learner learner, String rawQuery, Integer limit) {
        String trimmed = rawQuery == null ? "" : rawQuery.strip();
        if (trimmed.length() > WordNormalizer.MAX_LENGTH) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        int safeLimit = limit == null ? 12 : Math.max(1, Math.min(limit, 25));
        List<SavedWord> personal = learner != null && learner.authenticated()
                ? store.search(learner.userId(), trimmed.isEmpty() ? null : trimmed, null, null, false,
                        new PageBounds(0, safeLimit)).items()
                : List.of();
        List<DictionaryEntry> system = store.searchCatalog(trimmed, safeLimit);
        if (!trimmed.isEmpty() && system.isEmpty()) {
            String normalized = WordNormalizer.display(trimmed).toLowerCase(Locale.ROOT);
            if (!normalized.isEmpty()) {
                system = store.lookupCatalogEntry(normalized).map(List::of).orElse(List.of());
            }
        }
        return new DictionarySearchResult(trimmed, personal, system);
    }

    /**
     * Lưu từ. Idempotent theo (user, từ chuẩn hoá): lưu lại cùng từ trả về bản ghi cũ (created=false),
     * chỉ bổ sung nghĩa/ghi chú/ngữ cảnh còn trống, không ghi đè dữ liệu người học đã sửa.
     */
    public SaveResult save(Learner learner, SaveCommand command) {
        return save(learner,command,null);
    }

    private SaveResult save(Learner learner, SaveCommand command,java.util.Map<String,CatalogHint> hints) {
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
        String imageUrl = WordImagePolicy.clean(command.imageUrl());
        String sourceRef = clean(command.sourceRef(), 200);
        Instant now = clock.instant();

        // Re-read mutable learner data per row: preserves DB collation, repeated input and concurrent edits.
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
            if (merged.imageUrl() == null && imageUrl != null) {
                merged = merged.withMediaAndContext(imageUrl, merged.contextSentence(), now);
            }
            if (!merged.equals(current)) {
                merged = store.save(merged);
            }
            return new SaveResult(merged, false);
        }

        if (store.count(userId, null) >= MAX_WORDS_PER_USER) {
            throw new AppException(VocabularyErrorCode.WORDLIST_FULL);
        }

        CatalogHint hint = hints==null?store.lookupCatalog(normalized).orElse(null):hints.get(normalized);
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
                now,
                firstNonBlank(imageUrl, hint == null ? null : hint.imageUrl()));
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
        updated = updated.withMediaAndContext(
                command.replaceImage() ? WordImagePolicy.clean(command.imageUrl()) : current.imageUrl(),
                command.contextSentence() == null ? current.contextSentence() : clean(command.contextSentence(), 1000),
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
        return practice(learner, limit, true);
    }

    public List<SavedWord> practice(Learner learner, Integer limit, Boolean unmasteredOnly) {
        String userId = requireUser(learner);
        int resolved = limit == null ? 10 : limit;
        if (resolved < 1 || resolved > MAX_PRACTICE) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if (Boolean.FALSE.equals(unmasteredOnly)) {
            return store.allPracticeCandidates(userId, resolved);
        }
        List<SavedWord> candidates = store.practiceCandidates(userId, resolved);
        if (candidates.isEmpty()) {
            candidates = store.allPracticeCandidates(userId, resolved);
        }
        return candidates;
    }

    public record PracticeItem(SavedWord word, String itemMode, String clozePrompt) {
    }

    public record PracticeAvailability(java.util.Map<String, Long> counts, int maxSessionWords) {
    }

    private static final List<String> PRACTICE_MODES = List.of(
            "FLASHCARD", "TYPING", "LISTENING", "REVERSE", "CLOZE", "MIXED");

    /** Đếm toàn bộ sổ thuộc chủ sở hữu, trước khi cắt số từ của phiên và không đổi phạm vi ngầm. */
    public PracticeAvailability practiceAvailability(Learner learner, boolean learningOnly) {
        List<SavedWord> pool = practicePool(requireUser(learner), learningOnly);
        return availabilityFor(pool);
    }

    public PracticeAvailability availabilityFor(List<SavedWord> pool) {
        java.util.Map<String, Long> counts = new java.util.LinkedHashMap<>();
        for (String mode : PRACTICE_MODES) {
            counts.put(mode, pool.stream().filter(word -> practiceEligible(word, mode)).count());
        }
        return new PracticeAvailability(counts, MAX_PRACTICE);
    }

    /** Dùng chung quy tắc câu hỏi của SessionEngine; không ghi vào tiến độ SRS/catalog. */
    public List<PracticeItem> practicePlan(Learner learner, int limit, boolean learningOnly, String mode, long seed) {
        String userId = requireUser(learner);
        return planFor(practicePool(userId, learningOnly), limit, mode, seed);
    }

    public List<PracticeItem> planFor(List<SavedWord> pool, int limit, String mode, long seed) {
        if (limit < 1 || limit > MAX_PRACTICE || !PRACTICE_MODES.contains(mode)) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        List<SavedWord> eligible = pool.stream()
                .filter(word -> practiceEligible(word, mode)).limit(limit).toList();
        if (eligible.size() < limit) {
            throw new AppException(VocabularyErrorCode.INSUFFICIENT_ELIGIBLE_WORDS);
        }
        java.util.List<PracticeItem> items = new java.util.ArrayList<>();
        for (int i = 0; i < eligible.size(); i++) {
            SavedWord word = eligible.get(i);
            String itemMode = SessionEngine.resolveItemMode(mode, practiceWord(word), i, seed);
            items.add(new PracticeItem(word, itemMode, "CLOZE".equals(itemMode)
                    ? SessionEngine.makeClozePrompt(word.word(), word.contextSentence()) : null));
        }
        return items;
    }

    private List<SavedWord> practicePool(String userId, boolean learningOnly) {
        // Hạn mức sổ đã được chặn ở 5000 từ; lọc mode trước khi lấy tối đa 50 từ.
        return learningOnly ? store.practiceCandidates(userId, MAX_WORDS_PER_USER)
                : store.allPracticeCandidates(userId, MAX_WORDS_PER_USER);
    }

    private static boolean practiceEligible(SavedWord word, String mode) {
        if (word.word() == null || word.word().isBlank()) return false;
        if ("LISTENING".equals(mode)) return SessionEngine.canListen(practiceWord(word));
        if ("CLOZE".equals(mode)) {
            return SessionEngine.makeClozePrompt(word.word(), word.contextSentence()) != null;
        }
        // Các câu hỏi đảo nghĩa/gõ từ và MIXED cần nghĩa để không tạo câu hỏi rỗng.
        return word.meaning() != null && !word.meaning().isBlank();
    }

    private static SessionEngine.EligibleWord practiceWord(SavedWord word) {
        return new SessionEngine.EligibleWord(word.id(), word.word(), word.meaning(), word.pronunciation(),
                0, false, true, word.contextSentence(), word.imageUrl(), word.audioUrl());
    }

    /**
     * Nhập hàng loạt từ vựng (từ file Excel/CSV).
     * Bỏ qua dòng lỗi lẻ để không chặn toàn bộ file của người học.
     */
    public BatchImportResult importBatch(Learner learner, List<BatchImportItem> items) {
        return importBatch(learner,items,word->{});
    }

    BatchImportResult importBatch(Learner learner,List<BatchImportItem> items,java.util.function.Consumer<SavedWord> accepted) {
        requireUser(learner);
        writeGate.assertEnabled();
        if (items == null || items.isEmpty()) {
            return new BatchImportResult(0, 0, 0, 0, List.of());
        }
        var normalized=items.stream().filter(java.util.Objects::nonNull).map(BatchImportItem::word).filter(java.util.Objects::nonNull)
                .map(WordNormalizer::display).filter(w->!w.isEmpty() && w.length()<=WordNormalizer.MAX_LENGTH).map(w->w.toLowerCase(Locale.ROOT)).distinct().toList();
        java.util.Map<String,CatalogHint> hints=null;
        try{
            hints=store.lookupCatalogBatch(normalized);
        }catch(RuntimeException ignored){hints=null;} // Preserve per-row failure handling if a bulk read is unavailable.
        int created = 0;
        int updated = 0;
        int skipped = 0;
        java.util.List<SavedWord> savedList = new java.util.ArrayList<>();
        for (BatchImportItem item : items) {
            if (item == null || item.word() == null || item.word().isBlank()) {
                skipped++;
                continue;
            }
            SavedWord imported=null;
            try {
                SaveResult res = save(learner, new SaveCommand(
                        item.word(),
                        item.meaning(),
                        item.pronunciation(),
                        item.partOfSpeech(),
                        item.note(),
                        item.contextSentence(),
                        "MANUAL",
                        "EXCEL_IMPORT",
                        item.imageUrl()),hints);
                imported=res.word();
                if (res.created()) {
                    created++;
                } else {
                    updated++;
                }
                if (savedList.size() < 100) {
                    savedList.add(res.word());
                }
            } catch (AppException e) {
                if (e.getErrorCode() == VocabularyErrorCode.WORDLIST_FULL) {
                    throw e;
                }
                skipped++;
            } catch (Exception e) {
                skipped++;
            }
            if(imported!=null)accepted.accept(imported);
        }
        return new BatchImportResult(items.size(), created, updated, skipped, savedList);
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
