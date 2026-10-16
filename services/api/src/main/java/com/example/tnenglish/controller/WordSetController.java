package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.WordSetResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.service.interfaces.WordSetService;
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
@RequestMapping("/word-sets")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class WordSetController {

    WordSetService wordSetService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<WordSetResponse>>> list(
            @RequestParam Long vocabularySetId,
            @ParameterObject
            @PageableDefault(size = 50, sort = "displayOrder", direction = Sort.Direction.ASC) Pageable pageable) {
        PageResponse<WordSetResponse> data = wordSetService.list(vocabularySetId, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách unit từ vựng thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<WordSetResponse>> getById(@PathVariable Long id) {
        WordSetResponse data = wordSetService.getById(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy unit từ vựng thành công", data));
    }
}
