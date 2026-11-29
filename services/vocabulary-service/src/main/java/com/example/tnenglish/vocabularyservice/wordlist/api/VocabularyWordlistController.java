package com.example.tnenglish.vocabularyservice.wordlist.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.CatalogHint;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore.DictionaryEntry;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.Counts;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.LookupResult;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.SaveCommand;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.SaveResult;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService.UpdateCommand;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.List;

/**
 * My Wordlist — sổ từ cá nhân. Toàn bộ endpoint yêu cầu đăng nhập (anyRequest().authenticated()).
 * Không trả userId ra ngoài.
 */
@RestController
@RequestMapping("/vocabulary/me/wordlist")
public class VocabularyWordlistController {

    private final WordlistService wordlist;

    public VocabularyWordlistController(WordlistService wordlist) {
        this.wordlist = wordlist;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<SavedWordResponse>>> list(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String source,
            @RequestParam(required = false, defaultValue = "RECENT") String sort,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        PageBounds bounds = PageBounds.parse(page, size);
        PageResponse<SavedWord> result = wordlist.list(Learner.fromSecurityContext(), keyword, status, source, sort,
                bounds);
        PageResponse<SavedWordResponse> body = new PageResponse<>(
                result.items().stream().map(SavedWordResponse::of).toList(),
                result.page(), result.size(), result.totalElements(), result.totalPages(),
                result.hasNext(), result.hasPrevious());
        return ResponseEntity.ok(ApiResponse.success("Lấy sổ từ thành công", body));
    }

    @GetMapping("/stats")
    public ResponseEntity<ApiResponse<Counts>> stats() {
        return ResponseEntity.ok(ApiResponse.success("Thống kê sổ từ", wordlist.counts(Learner.fromSecurityContext())));
    }

    @GetMapping("/lookup")
    public ResponseEntity<ApiResponse<LookupResponse>> lookup(@RequestParam String word) {
        LookupResult result = wordlist.lookup(Learner.fromSecurityContext(), word);
        LookupResponse body = new LookupResponse(
                result.word(),
                result.saved(),
                result.savedId(),
                result.catalog(),
                result.savedWord() == null ? null : SavedWordResponse.of(result.savedWord()),
                result.dictionaryEntry());
        return ResponseEntity.ok(ApiResponse.success("Tra từ", body));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<SaveWordResponse>> save(@Valid @RequestBody SaveWordBody body) {
        SaveResult result = wordlist.save(Learner.fromSecurityContext(), new SaveCommand(
                body.word(), body.meaning(), body.pronunciation(), body.partOfSpeech(), body.note(),
                body.contextSentence(), body.source(), body.sourceRef(), body.imageUrl()));
        SaveWordResponse response = new SaveWordResponse(SavedWordResponse.of(result.word()), result.created());
        return ResponseEntity.status(result.created() ? HttpStatus.CREATED : HttpStatus.OK)
                .body(ApiResponse.success(result.created() ? "Đã lưu từ vào sổ" : "Từ đã có trong sổ", response));
    }

    @PatchMapping("/{id}")
    public ResponseEntity<ApiResponse<SavedWordResponse>> update(
            @PathVariable long id, @Valid @RequestBody UpdateWordBody body) {
        SavedWord updated = wordlist.update(Learner.fromSecurityContext(), id, new UpdateCommand(
                body.meaning(), body.pronunciation(), body.partOfSpeech(), body.note(), body.mastered(),
                body.contextSentence(), body.imageUrl(), Boolean.TRUE.equals(body.replaceImage())));
        return ResponseEntity.ok(ApiResponse.success("Đã cập nhật từ", SavedWordResponse.of(updated)));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable long id) {
        wordlist.delete(Learner.fromSecurityContext(), id);
        return ResponseEntity.ok(ApiResponse.success("Đã xoá từ khỏi sổ"));
    }

    @GetMapping("/practice")
    public ResponseEntity<ApiResponse<List<SavedWordResponse>>> practice(
            @RequestParam(required = false) Integer limit,
            @RequestParam(required = false, defaultValue = "true") Boolean unmasteredOnly) {
        List<SavedWordResponse> items = wordlist.practice(Learner.fromSecurityContext(), limit, unmasteredOnly).stream()
                .map(SavedWordResponse::of)
                .toList();
        return ResponseEntity.ok(ApiResponse.success("Từ cần ôn", items));
    }

    @GetMapping("/practice/availability")
    public ResponseEntity<ApiResponse<WordlistService.PracticeAvailability>> practiceAvailability(
            @RequestParam(defaultValue = "true") boolean unmasteredOnly) {
        return ResponseEntity.ok(ApiResponse.success("Số từ theo chế độ ôn",
                wordlist.practiceAvailability(Learner.fromSecurityContext(), unmasteredOnly)));
    }

    @GetMapping("/practice/plan")
    public ResponseEntity<ApiResponse<List<PracticeItemResponse>>> practicePlan(
            @RequestParam(defaultValue = "10") int limit,
            @RequestParam(defaultValue = "true") boolean unmasteredOnly,
            @RequestParam(defaultValue = "FLASHCARD") String mode,
            @RequestParam(defaultValue = "1") long seed) {
        var items = wordlist.practicePlan(Learner.fromSecurityContext(), limit, unmasteredOnly, mode, seed).stream()
                .map(item -> new PracticeItemResponse(SavedWordResponse.of(item.word()), item.itemMode(), item.clozePrompt()))
                .toList();
        return ResponseEntity.ok(ApiResponse.success("Câu hỏi ôn sổ từ", items));
    }

    public record PracticeItemResponse(SavedWordResponse word, String itemMode, String clozePrompt) {
    }

    @PostMapping("/import")
    public ResponseEntity<ApiResponse<BatchImportResponse>> importBatch(
            @Valid @RequestBody BatchImportBody body) {
        var items = body.items().stream()
                .map(i -> new WordlistService.BatchImportItem(
                        i.word(), i.meaning(), i.pronunciation(), i.partOfSpeech(), i.note(), i.contextSentence(), i.imageUrl()))
                .toList();
        WordlistService.BatchImportResult result = wordlist.importBatch(Learner.fromSecurityContext(), items);
        BatchImportResponse response = new BatchImportResponse(
                result.totalProcessed(),
                result.createdCount(),
                result.updatedCount(),
                result.skippedCount(),
                result.savedWords().stream().map(SavedWordResponse::of).toList());
        return ResponseEntity.ok(ApiResponse.success(
                String.format("Nhập thành công: %d từ mới, %d từ cập nhật", result.createdCount(), result.updatedCount()),
                response));
    }

    @PostMapping("/{id}/review")
    public ResponseEntity<ApiResponse<SavedWordResponse>> review(
            @PathVariable long id, @Valid @RequestBody ReviewBody body) {
        SavedWord reviewed = wordlist.review(Learner.fromSecurityContext(), id, body.correct());
        return ResponseEntity.ok(ApiResponse.success("Đã ghi nhận lượt ôn", SavedWordResponse.of(reviewed)));
    }

    public record SaveWordBody(
            @NotBlank @Size(max = 200) String word,
            @Size(max = 500) String meaning,
            @Size(max = 255) String pronunciation,
            @Size(max = 20) String partOfSpeech,
            @Size(max = 1000) String note,
            @Size(max = 1000) String contextSentence,
            @Size(max = 20) String source,
            @Size(max = 200) String sourceRef,
            @Size(max = 500) String imageUrl) {
    }

    public record UpdateWordBody(
            @Size(max = 500) String meaning,
            @Size(max = 255) String pronunciation,
            @Size(max = 20) String partOfSpeech,
            @Size(max = 1000) String note,
            Boolean mastered,
            @Size(max = 1000) String contextSentence,
            @Size(max = 500) String imageUrl,
            Boolean replaceImage) {
    }

    public record ReviewBody(@NotNull Boolean correct) {
    }

    public record BatchImportItemBody(
            @NotBlank @Size(max = 200) String word,
            @Size(max = 500) String meaning,
            @Size(max = 255) String pronunciation,
            @Size(max = 20) String partOfSpeech,
            @Size(max = 1000) String note,
            @Size(max = 1000) String contextSentence,
            @Size(max = 500) String imageUrl) {
    }

    public record BatchImportBody(
            @NotNull @Size(min = 1, max = 500) List<@Valid BatchImportItemBody> items) {
    }

    public record BatchImportResponse(
            int totalProcessed,
            int createdCount,
            int updatedCount,
            int skippedCount,
            List<SavedWordResponse> savedWords) {
    }

    public record LookupResponse(
            String word,
            boolean saved,
            Long savedId,
            CatalogHint catalog,
            SavedWordResponse savedWord,
            DictionaryEntry dictionaryEntry) {
    }

    public record SaveWordResponse(SavedWordResponse word, boolean created) {
    }

    public record SavedWordResponse(
            Long id,
            String word,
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
        static SavedWordResponse of(SavedWord w) {
            return new SavedWordResponse(w.id(), w.word(), w.meaning(), w.pronunciation(), w.partOfSpeech(),
                    w.audioUrl(), w.note(), w.contextSentence(), w.source(), w.sourceRef(), w.vocabularyId(),
                    w.mastered(), w.reviewCount(), w.correctStreak(), w.lastReviewedAt(), w.createdAt(),
                    w.updatedAt(), w.imageUrl());
        }
    }
}
