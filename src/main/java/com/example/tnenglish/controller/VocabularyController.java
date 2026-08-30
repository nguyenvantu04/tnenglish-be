package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.VocabularyResponse;
import com.example.tnenglish.service.interfaces.VocabularyService;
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
@RequestMapping("/vocabularies")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class VocabularyController {

    VocabularyService vocabularyService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<VocabularyResponse>>> list(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Long wordSetId,
            @RequestParam(required = false) Long vocabularySetId,
            @ParameterObject
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        PageResponse<VocabularyResponse> data = vocabularyService.list(keyword, wordSetId, vocabularySetId, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách từ vựng thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<VocabularyResponse>> getById(@PathVariable Long id) {
        VocabularyResponse data = vocabularyService.getById(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy từ vựng thành công", data));
    }
}
