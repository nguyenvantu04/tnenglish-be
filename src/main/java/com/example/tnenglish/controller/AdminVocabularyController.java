package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.request.VocabularyCreateRequest;
import com.example.tnenglish.dto.request.VocabularyUpdateRequest;
import com.example.tnenglish.dto.response.VocabularyResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.service.interfaces.VocabularyService;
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
 * Quản trị Vocabulary (admin). list/getById gồm cả bản ghi đã xoá mềm.
 */
@RestController
@RequestMapping("/admin/vocabularies")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminVocabularyController {

    VocabularyService vocabularyService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<VocabularyResponse>>> list(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Long wordSetId,
            @RequestParam(required = false) Long vocabularySetId,
            @ParameterObject
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        PageResponse<VocabularyResponse> data =
                vocabularyService.listForAdmin(keyword, wordSetId, vocabularySetId, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách từ vựng (admin) thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<VocabularyResponse>> getById(@PathVariable Long id) {
        VocabularyResponse data = vocabularyService.getByIdForAdmin(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy từ vựng (admin) thành công", data));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<VocabularyResponse>> create(
            @RequestBody @Valid VocabularyCreateRequest request) {
        VocabularyResponse data = vocabularyService.create(request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo từ vựng thành công", data));
    }

    @PutMapping("/{id}")
    public ResponseEntity<ApiResponse<VocabularyResponse>> update(
            @PathVariable Long id,
            @RequestBody @Valid VocabularyUpdateRequest request) {
        VocabularyResponse data = vocabularyService.update(id, request);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật từ vựng thành công", data));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable Long id) {
        vocabularyService.delete(id);
        return ResponseEntity.ok(ApiResponse.success("Xoá từ vựng thành công"));
    }

    @PutMapping("/{id}/restore")
    public ResponseEntity<ApiResponse<VocabularyResponse>> restore(@PathVariable Long id) {
        VocabularyResponse data = vocabularyService.restore(id);
        return ResponseEntity.ok(ApiResponse.success("Khôi phục từ vựng thành công", data));
    }
}
