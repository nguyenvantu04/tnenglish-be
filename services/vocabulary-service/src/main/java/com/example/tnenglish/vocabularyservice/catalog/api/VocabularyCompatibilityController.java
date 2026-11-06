package com.example.tnenglish.vocabularyservice.catalog.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.CollectionCardResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordSetResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Alias đọc trên chính service. Gateway chưa route các path này, nên api vẫn là owner live.
 * Không có alias /categories: taxonomy đó còn được dictation tham chiếu.
 */
@RestController
public class VocabularyCompatibilityController {
    private final CatalogQueryService catalog;

    public VocabularyCompatibilityController(CatalogQueryService catalog) {
        this.catalog = catalog;
    }

    @GetMapping("/vocabulary-sets")
    public ResponseEntity<ApiResponse<PageResponse<CollectionCardResponse>>> sets(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Long categoryId,
            @RequestParam(required = false) String categorySlug,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ok(catalog.listCollections(keyword, categoryId, categorySlug, page, size, false));
    }

    @GetMapping("/vocabulary-sets/slug/{slug}")
    public ResponseEntity<ApiResponse<CollectionCardResponse>> bySlug(@PathVariable String slug) {
        return ok(catalog.collectionBySlug(slug));
    }

    @GetMapping("/vocabulary-sets/{id}")
    public ResponseEntity<ApiResponse<CollectionCardResponse>> byId(@PathVariable long id) {
        return ok(catalog.collection(id, false));
    }

    @GetMapping("/word-sets")
    public ResponseEntity<ApiResponse<PageResponse<WordSetResponse>>> wordSets(
            @RequestParam Long vocabularySetId,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ok(catalog.listWordSets(vocabularySetId, page, size));
    }

    @GetMapping("/word-sets/{id}")
    public ResponseEntity<ApiResponse<WordSetResponse>> wordSet(@PathVariable long id) {
        return ok(catalog.wordSet(id));
    }

    @GetMapping("/vocabularies")
    public ResponseEntity<ApiResponse<PageResponse<WordResponse>>> words(
            @RequestParam(required = false) Long wordSetId,
            @RequestParam(required = false) Long vocabularySetId,
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ok(catalog.listWords(wordSetId, vocabularySetId, keyword, page, size, false));
    }

    @GetMapping("/vocabularies/{id}")
    public ResponseEntity<ApiResponse<WordResponse>> word(@PathVariable long id) {
        return ok(catalog.word(id, false));
    }

    @GetMapping("/admin/vocabulary-sets")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<PageResponse<CollectionCardResponse>>> adminSets(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ok(catalog.listCollections(keyword, null, null, page, size, true));
    }

    @GetMapping("/admin/word-sets/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<WordSetResponse>> adminWordSet(@PathVariable long id) {
        return ok(catalog.wordSet(id));
    }

    @GetMapping("/admin/vocabularies/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<WordResponse>> adminWord(@PathVariable long id) {
        return ok(catalog.word(id, true));
    }

    private static <T> ResponseEntity<ApiResponse<T>> ok(T data) {
        return ResponseEntity.ok(ApiResponse.success("Tương thích catalog vocabulary", data));
    }
}
