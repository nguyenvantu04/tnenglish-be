package com.example.tnenglish.controller;

import com.example.tnenglish.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dto.request.DictationStatusUpdateRequest;
import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.DictationLessonResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.service.interfaces.DictationService;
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

@RestController
@RequestMapping("/admin/dictation-lessons")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminDictationController {

    DictationService dictationService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<DictationLessonResponse>>> list(
            @ParameterObject
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        PageResponse<DictationLessonResponse> data = dictationService.listForAdmin(pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách bài nghe (admin) thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> getById(@PathVariable Long id) {
        DictationLessonResponse data = dictationService.getByIdForAdmin(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy bài nghe (admin) thành công", data));
    }


    @PutMapping("/{id}")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> update(
            @PathVariable Long id,
            @RequestBody @Valid DictationLessonUpdateRequest request) {
        DictationLessonResponse data = dictationService.update(id, request);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật bài nghe thành công", data));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable Long id) {
        dictationService.delete(id);
        return ResponseEntity.ok(ApiResponse.success("Xoá bài nghe thành công"));
    }

    @PutMapping("/{id}/restore")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> restore(@PathVariable Long id) {
        DictationLessonResponse data = dictationService.restore(id);
        return ResponseEntity.ok(ApiResponse.success("Khôi phục bài nghe thành công", data));
    }

    @PutMapping("/{id}/status")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> updateStatus(
            @PathVariable Long id,
            @RequestBody @Valid DictationStatusUpdateRequest request) {
        DictationLessonResponse data = dictationService.updateStatus(id, request.status());
        return ResponseEntity.ok(ApiResponse.success("Cập nhật trạng thái thành công", data));
    }

    @PostMapping("/auto")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> createAuto(
            @RequestBody @Valid DictationLessonAutoCreateRequest request) {
        DictationLessonResponse data = dictationService.createFromSubtitles(request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo bài nghe tự động thành công", data));
    }
}
