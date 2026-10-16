package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.request.ReviewRequest;
import com.example.tnenglish.dto.response.DueWordResponse;
import com.example.tnenglish.dto.response.ProgressStatsResponse;
import com.example.tnenglish.dto.response.UserVocabularyProgressResponse;
import com.example.tnenglish.dto.response.WordSetProgressStatsResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.service.interfaces.UserVocabularyProgressService;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;


@RestController
@RequestMapping("/me/vocabulary-progress")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class UserVocabularyProgressController {

    UserVocabularyProgressService progressService;

    @PostMapping("/{vocabularyId}/review")
    public ResponseEntity<ApiResponse<UserVocabularyProgressResponse>> review(
            @PathVariable Long vocabularyId,
            @RequestBody @Valid ReviewRequest request) {
        UserVocabularyProgressResponse data = progressService.review(vocabularyId, request);
        return ResponseEntity.ok(ApiResponse.success("Ghi nhận kết quả ôn tập thành công", data));
    }

    @GetMapping("/due")
    public ResponseEntity<ApiResponse<PageResponse<DueWordResponse>>> getDueWords(
            @ParameterObject
            @PageableDefault(size = 20, sort = "nextReviewAt", direction = Sort.Direction.ASC) Pageable pageable) {
        PageResponse<DueWordResponse> data = progressService.getDueWords(pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách từ cần ôn thành công", data));
    }

    @GetMapping("/stats")
    public ResponseEntity<ApiResponse<ProgressStatsResponse>> getStats() {
        ProgressStatsResponse data = progressService.getStats();
        return ResponseEntity.ok(ApiResponse.success("Lấy thống kê tiến độ thành công", data));
    }

    @GetMapping("/stats/word-set/{wordSetId}")
    public ResponseEntity<ApiResponse<WordSetProgressStatsResponse>> getStatsByWordSet(
            @PathVariable Long wordSetId) {
        WordSetProgressStatsResponse data = progressService.getStatsByWordSet(wordSetId);
        return ResponseEntity.ok(ApiResponse.success("Lấy thống kê tiến độ theo unit thành công", data));
    }

    @GetMapping("/due/word-set/{wordSetId}")
    public ResponseEntity<ApiResponse<PageResponse<DueWordResponse>>> getDueWordsByWordSet(
            @PathVariable Long wordSetId,
            @ParameterObject
            @PageableDefault(size = 20, sort = "nextReviewAt", direction = Sort.Direction.ASC) Pageable pageable) {
        PageResponse<DueWordResponse> data = progressService.getDueWordsByWordSet(wordSetId, pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách từ cần ôn theo unit thành công", data));
    }

    @GetMapping("/word-set/{wordSetId}")
    public ResponseEntity<ApiResponse<List<UserVocabularyProgressResponse>>> getProgressByWordSet(
            @PathVariable Long wordSetId) {
        List<UserVocabularyProgressResponse> data = progressService.getProgressByWordSet(wordSetId);
        return ResponseEntity.ok(ApiResponse.success("Lấy tiến độ theo unit thành công", data));
    }
}
