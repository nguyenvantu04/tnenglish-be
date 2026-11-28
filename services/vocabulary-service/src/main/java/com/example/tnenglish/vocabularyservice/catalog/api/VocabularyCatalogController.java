package com.example.tnenglish.vocabularyservice.catalog.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.CategoryResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.CollectionCardResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordSetResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import com.example.tnenglish.vocabularyservice.media.MediaUrlPolicy;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/vocabulary")
public class VocabularyCatalogController {
    private final CatalogQueryService catalog;
    private final MediaUrlPolicy mediaUrlPolicy = new MediaUrlPolicy();

    public VocabularyCatalogController(CatalogQueryService catalog) {
        this.catalog = catalog;
    }

    @GetMapping("/collections")
    public ResponseEntity<ApiResponse<PageResponse<CollectionCardResponse>>> collections(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Long categoryId,
            @RequestParam(required = false) String categorySlug,
            @RequestParam(required = false) Long topicId,
            @RequestParam(required = false) String level,
            @RequestParam(required = false) String goal,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ok("Lấy danh sách bộ từ vựng thành công",
                catalog.listCollections(keyword, categoryId, categorySlug, page, size, false, topicId, level, goal));
    }

    @GetMapping("/collections/slug/{slug}")
    public ResponseEntity<ApiResponse<CollectionCardResponse>> collectionBySlug(@PathVariable String slug) {
        return ok("Lấy bộ từ vựng thành công", catalog.collectionBySlug(slug));
    }

    @GetMapping("/collections/{id}")
    public ResponseEntity<ApiResponse<CollectionCardResponse>> collection(@PathVariable long id) {
        return ok("Lấy bộ từ vựng thành công", catalog.collection(id, false));
    }

    @GetMapping("/categories")
    public ResponseEntity<ApiResponse<PageResponse<CategoryResponse>>> categories(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ok("Lấy danh mục vocabulary thành công", catalog.listCategories(keyword, page, size));
    }

    @GetMapping("/categories/{id}")
    public ResponseEntity<ApiResponse<CategoryResponse>> category(@PathVariable long id) {
        return ok("Lấy danh mục vocabulary thành công", catalog.category(id));
    }

    @GetMapping("/word-sets")
    public ResponseEntity<ApiResponse<PageResponse<WordSetResponse>>> wordSets(
            @RequestParam(required = false) Long collectionId,
            @RequestParam(required = false) Long vocabularySetId,
            @RequestParam(required = false) String level,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        long id = collectionId != null ? collectionId : required(vocabularySetId);
        return ok("Lấy danh sách nhóm từ thành công", catalog.listWordSets(id, page, size, level));
    }

    @GetMapping("/word-sets/{id}")
    public ResponseEntity<ApiResponse<WordSetResponse>> wordSet(@PathVariable long id) {
        return ok("Lấy nhóm từ thành công", catalog.wordSet(id));
    }

    @GetMapping("/words")
    public ResponseEntity<ApiResponse<PageResponse<WordResponse>>> words(
            @RequestParam(required = false) Long wordSetId,
            @RequestParam(required = false) Long collectionId,
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ok("Lấy danh sách từ thành công",
                catalog.listWords(wordSetId, collectionId, keyword, page, size, false));
    }

    @GetMapping("/words/{id}")
    public ResponseEntity<ApiResponse<WordResponse>> word(@PathVariable long id) {
        return ok("Lấy từ thành công", catalog.word(id, false));
    }

    @GetMapping("/word-sets/{id}/game-pool")
    public ResponseEntity<ApiResponse<PageResponse<WordResponse>>> wordSetGamePool(
            @PathVariable long id,
            @RequestParam(required = false, defaultValue = "50") Integer limit) {
        int bounded = limit == null ? 50 : Math.min(Math.max(limit, 4), 100);
        return ok("Lấy danh sách từ cho trò chơi thành công",
                catalog.listWords(id, null, null, 0, bounded, false));
    }

    @GetMapping("/collections/{id}/game-pool")
    public ResponseEntity<ApiResponse<PageResponse<WordResponse>>> collectionGamePool(
            @PathVariable long id,
            @RequestParam(required = false, defaultValue = "50") Integer limit) {
        int bounded = limit == null ? 50 : Math.min(Math.max(limit, 4), 100);
        return ok("Lấy danh sách từ cho trò chơi thành công",
                catalog.listWords(null, id, null, 0, bounded, false));
    }

    @GetMapping("/media/{assetId}")
    public ResponseEntity<ApiResponse<CatalogResponses.MediaMetadataResponse>> media(@PathVariable String assetId) {
        mediaUrlPolicy.requireSafeAssetId(assetId);
        return ok("Lấy metadata media thành công", catalog.media(assetId));
    }

    private static long required(Long id) {
        if (id == null) {
            throw new com.example.tnenglish.common.exception.AppException(
                    com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode.INVALID_PAGE);
        }
        return id;
    }

    private static <T> ResponseEntity<ApiResponse<T>> ok(String message, T data) {
        return ResponseEntity.ok(ApiResponse.success(message, data));
    }
}
