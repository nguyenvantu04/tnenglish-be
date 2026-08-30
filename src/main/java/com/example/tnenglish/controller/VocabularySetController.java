package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.VocabularySetResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.service.interfaces.VocabularySetService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;


@RestController
@RequestMapping("/vocabulary-sets")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class VocabularySetController {

    VocabularySetService vocabularySetService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<VocabularySetResponse>>> list(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Long categoryId,
            @RequestParam(required = false) String categorySlug,
            @ParameterObject
            @PageableDefault(size = 20, sort = "displayOrder", direction = Sort.Direction.ASC) Pageable pageable) {
        PageResponse<VocabularySetResponse> data =
                vocabularySetService.list(keyword, categoryId, categorySlug, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách bộ từ vựng thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<VocabularySetResponse>> getById(@PathVariable Long id) {
        VocabularySetResponse data = vocabularySetService.getById(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy bộ từ vựng thành công", data));
    }

    @GetMapping("/slug/{slug}")
    public ResponseEntity<ApiResponse<VocabularySetResponse>> getBySlug(@PathVariable String slug) {
        VocabularySetResponse data = vocabularySetService.getBySlug(slug);
        return ResponseEntity.ok(ApiResponse.success("Lấy bộ từ vựng thành công", data));
    }
}
