package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.request.CategoryCreateRequest;
import com.example.tnenglish.dto.request.CategoryUpdateRequest;
import com.example.tnenglish.dto.response.CategoryResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.service.interfaces.CategoryService;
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
 * Quản trị Category (admin). Khác controller public: list/getById gồm cả bản ghi đã xoá mềm.
 */
@RestController
@RequestMapping("/admin/categories")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminCategoryController {

    CategoryService categoryService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<CategoryResponse>>> list(
            @RequestParam(required = false) String keyword,
            @ParameterObject
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        PageResponse<CategoryResponse> data = categoryService.listForAdmin(keyword, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách chủ đề (admin) thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<CategoryResponse>> getById(@PathVariable Long id) {
        CategoryResponse data = categoryService.getByIdForAdmin(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy chủ đề (admin) thành công", data));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<CategoryResponse>> create(
            @RequestBody @Valid CategoryCreateRequest request) {
        CategoryResponse data = categoryService.create(request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo chủ đề thành công", data));
    }

    @PutMapping("/{id}")
    public ResponseEntity<ApiResponse<CategoryResponse>> update(
            @PathVariable Long id,
            @RequestBody @Valid CategoryUpdateRequest request) {
        CategoryResponse data = categoryService.update(id, request);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật chủ đề thành công", data));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable Long id) {
        categoryService.delete(id);
        return ResponseEntity.ok(ApiResponse.success("Xoá chủ đề thành công"));
    }

    @PutMapping("/{id}/restore")
    public ResponseEntity<ApiResponse<CategoryResponse>> restore(@PathVariable Long id) {
        CategoryResponse data = categoryService.restore(id);
        return ResponseEntity.ok(ApiResponse.success("Khôi phục chủ đề thành công", data));
    }
}
