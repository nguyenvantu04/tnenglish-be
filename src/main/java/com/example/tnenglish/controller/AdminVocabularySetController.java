package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.request.VocabularySetCreateRequest;
import com.example.tnenglish.dto.request.VocabularySetUpdateRequest;
import com.example.tnenglish.dto.response.VocabularySetResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.service.interfaces.VocabularySetService;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/**
 * Quản trị VocabularySet (admin). list/getById gồm cả bộ chưa publish & đã xoá mềm.
 */
@RestController
@RequestMapping("/admin/vocabulary-sets")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminVocabularySetController {

    VocabularySetService vocabularySetService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<VocabularySetResponse>>> list(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Long categoryId,
            @ParameterObject
            @PageableDefault(size = 20, sort = "displayOrder", direction = Sort.Direction.ASC) Pageable pageable) {
        PageResponse<VocabularySetResponse> data = vocabularySetService.listForAdmin(keyword, categoryId, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách bộ từ vựng (admin) thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<VocabularySetResponse>> getById(@PathVariable Long id) {
        VocabularySetResponse data = vocabularySetService.getByIdForAdmin(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy bộ từ vựng (admin) thành công", data));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<VocabularySetResponse>> create(
            @RequestBody @Valid VocabularySetCreateRequest request) {
        VocabularySetResponse data = vocabularySetService.create(request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo bộ từ vựng thành công", data));
    }

    @PutMapping("/{id}")
    public ResponseEntity<ApiResponse<VocabularySetResponse>> update(
            @PathVariable Long id,
            @RequestBody @Valid VocabularySetUpdateRequest request) {
        VocabularySetResponse data = vocabularySetService.update(id, request);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật bộ từ vựng thành công", data));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable Long id) {
        vocabularySetService.delete(id);
        return ResponseEntity.ok(ApiResponse.success("Xoá bộ từ vựng thành công"));
    }

    @PutMapping("/{id}/restore")
    public ResponseEntity<ApiResponse<VocabularySetResponse>> restore(@PathVariable Long id) {
        VocabularySetResponse data = vocabularySetService.restore(id);
        return ResponseEntity.ok(ApiResponse.success("Khôi phục bộ từ vựng thành công", data));
    }

}
