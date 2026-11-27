package com.example.tnenglish.vocabularyservice.wordlist.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.wordlist.application.PersonalWordSetService;
import com.example.tnenglish.vocabularyservice.wordlist.application.WordlistService;
import com.example.tnenglish.vocabularyservice.wordlist.api.VocabularyWordlistController.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.context.annotation.Profile;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.util.List;
import java.util.UUID;

@RestController
@Profile("!test")
@RequestMapping("/vocabulary")
public class PersonalWordSetController {
    private final PersonalWordSetService sets;
    private final WordlistService words;
    public PersonalWordSetController(PersonalWordSetService sets, WordlistService words) { this.sets = sets; this.words = words; }
    public record CreateSetBody(@NotBlank @Size(max=100) String name, @Size(max=500) String description, @NotNull UUID requestId) { }
    public record EditSetBody(@NotBlank @Size(max=100) String name, @Size(max=500) String description) { }
    public record ShareBody(boolean enabled, boolean rotate) { }
    public record MemberBody(@NotEmpty @Size(max=500) List<@NotNull @Positive Long> wordIds, boolean add) { }
    public record CopyBody(@NotNull UUID requestId) { }
    @GetMapping("/me/word-sets")
    public Object list() { return ok(sets.list(Learner.fromSecurityContext())); }
    @PostMapping("/me/word-sets")
    public Object create(@Valid @RequestBody CreateSetBody body) {
        return ok(sets.create(Learner.fromSecurityContext(), body.name(), body.description(), body.requestId()));
    }
    @PatchMapping("/me/word-sets/{id}")
    public Object update(@PathVariable long id, @Valid @RequestBody EditSetBody body) {
        return ok(sets.update(Learner.fromSecurityContext(), id, body.name(), body.description()));
    }
    @DeleteMapping("/me/word-sets/{id}")
    public Object delete(@PathVariable long id) { sets.delete(Learner.fromSecurityContext(), id); return ok(null); }
    @PatchMapping("/me/word-sets/{id}/share")
    public Object share(@PathVariable long id, @Valid @RequestBody ShareBody body) {
        return ok(sets.share(Learner.fromSecurityContext(), id, body.enabled(), body.rotate()));
    }
    @PatchMapping("/me/word-sets/{id}/members")
    public Object members(@PathVariable long id, @Valid @RequestBody MemberBody body) {
        sets.members(Learner.fromSecurityContext(), id, body.wordIds(), body.add()); return ok(null);
    }
    @GetMapping("/me/word-sets/{id}/words")
    public Object listWords(@PathVariable long id, @RequestParam(required=false) String keyword,
                           @RequestParam(required=false) String status, @RequestParam(required=false) String source,
                           @RequestParam(defaultValue="RECENT") String sort, @RequestParam(required=false) Integer page,
                           @RequestParam(required=false) Integer size) {
        var result = sets.listWords(Learner.fromSecurityContext(), id, keyword, status, source, sort, PageBounds.parse(page, size));
        return ok(new PageResponse<>(result.items().stream().map(SavedWordResponse::of).toList(), result.page(),
                result.size(), result.totalElements(), result.totalPages(), result.hasNext(), result.hasPrevious()));
    }
    @GetMapping("/me/word-sets/{id}/stats")
    public Object stats(@PathVariable long id) { return ok(sets.counts(Learner.fromSecurityContext(), id)); }
    @PostMapping("/me/word-sets/{id}/words")
    public Object save(@PathVariable long id, @Valid @RequestBody SaveWordBody body) {
        var result = sets.saveWord(Learner.fromSecurityContext(), id, new WordlistService.SaveCommand(body.word(), body.meaning(),
                body.pronunciation(), body.partOfSpeech(), body.note(), body.contextSentence(), body.source(), body.sourceRef(), body.imageUrl()));
        return ok(new SaveWordResponse(SavedWordResponse.of(result.word()), result.created()));
    }
    @PostMapping("/me/word-sets/{id}/import")
    public Object importBatch(@PathVariable long id, @Valid @RequestBody BatchImportBody body) {
        var items = body.items().stream().map(i -> new WordlistService.BatchImportItem(i.word(), i.meaning(), i.pronunciation(),
                i.partOfSpeech(), i.note(), i.contextSentence(), i.imageUrl())).toList();
        var result = sets.importWords(Learner.fromSecurityContext(), id, items);
        return ok(new BatchImportResponse(result.totalProcessed(), result.createdCount(), result.updatedCount(), result.skippedCount(),
                result.savedWords().stream().map(SavedWordResponse::of).toList()));
    }
    @GetMapping("/me/word-sets/{id}/practice/availability")
    public Object availability(@PathVariable long id, @RequestParam(defaultValue="true") boolean unmasteredOnly) {
        return ok(words.availabilityFor(sets.pool(Learner.fromSecurityContext(), id, unmasteredOnly)));
    }
    @GetMapping("/me/word-sets/{id}/practice/plan")
    public Object plan(@PathVariable long id, @RequestParam(defaultValue="10") int limit,
                       @RequestParam(defaultValue="true") boolean unmasteredOnly,
                       @RequestParam(defaultValue="FLASHCARD") String mode, @RequestParam(defaultValue="1") long seed) {
        return ok(words.planFor(sets.pool(Learner.fromSecurityContext(), id, unmasteredOnly), limit, mode, seed).stream()
                .map(item -> new PracticeItemResponse(SavedWordResponse.of(item.word()), item.itemMode(), item.clozePrompt())).toList());
    }
    @GetMapping("/shared/word-sets/{token}")
    public Object shared(@PathVariable String token) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header("Referrer-Policy", "no-referrer")
                .header("X-Robots-Tag", "noindex, nofollow").body(ApiResponse.success("Bộ từ được chia sẻ", sets.shared(token)));
    }
    // POST không nằm trong permitAll: đăng nhập mới được tạo bản sao riêng.
    @PostMapping("/shared/word-sets/{token}/copy")
    public Object copy(@PathVariable String token, @Valid @RequestBody CopyBody body) {
        return ok(sets.copy(Learner.fromSecurityContext(), token, body.requestId()));
    }
    private static <T> ResponseEntity<ApiResponse<T>> ok(T body) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(ApiResponse.success("Thành công", body));
    }
}
