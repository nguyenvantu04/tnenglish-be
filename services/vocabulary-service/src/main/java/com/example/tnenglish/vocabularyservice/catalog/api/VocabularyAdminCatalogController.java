package com.example.tnenglish.vocabularyservice.catalog.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.CollectionCardResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Authentication không đủ. Method security bắt ROLE_ADMIN. Chỉ đọc, không ghi. */
@RestController
@RequestMapping("/vocabulary/admin")
@PreAuthorize("hasRole('ADMIN')")
public class VocabularyAdminCatalogController {
    private final CatalogQueryService catalog;

    public VocabularyAdminCatalogController(CatalogQueryService catalog) {
        this.catalog = catalog;
    }

    @GetMapping("/collections")
    public ResponseEntity<ApiResponse<PageResponse<CollectionCardResponse>>> collections(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        return ResponseEntity.ok(ApiResponse.success(
                "Lấy bộ từ gồm bản chưa publish",
                catalog.listCollections(keyword, null, null, page, size, true)));
    }

    @GetMapping("/collections/{id}")
    public ResponseEntity<ApiResponse<CollectionCardResponse>> collection(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Lấy bộ từ admin", catalog.collection(id, true)));
    }

    @GetMapping("/words/{id}")
    public ResponseEntity<ApiResponse<WordResponse>> word(@PathVariable long id) {
        return ResponseEntity.ok(ApiResponse.success("Lấy từ admin", catalog.word(id, true, true)));
    }
}
