package com.example.tnenglish.controller;

import com.example.tnenglish.dto.request.DictationSubmitRequest;
import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.DictationLessonResponse;
import com.example.tnenglish.dto.response.DictationSubmitResponse;
import com.example.tnenglish.dto.response.PageResponse;
import com.example.tnenglish.dto.response.RelatedDictationLessonResponse;
import com.example.tnenglish.service.interfaces.DictationService;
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
@RequestMapping("/dictation-lessons")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class DictationController {

    DictationService dictationService;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<DictationLessonResponse>>> list(
            @ParameterObject
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        PageResponse<DictationLessonResponse> data = dictationService.list(pageable);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách bài nghe thành công", data));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> getById(@PathVariable Long id) {
        DictationLessonResponse data = dictationService.getById(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy bài nghe thành công", data));
    }

    @GetMapping("/{id}/related")
    public ResponseEntity<ApiResponse<List<RelatedDictationLessonResponse>>> getRelated(@PathVariable Long id) {
        List<RelatedDictationLessonResponse> data = dictationService.getRelatedLessons(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy bài cùng chủ đề thành công", data));
    }

    @PostMapping("/sentences/{sentenceId}/submit")
    public ResponseEntity<ApiResponse<DictationSubmitResponse>> submit(
            @PathVariable Long sentenceId,
            @RequestBody @Valid DictationSubmitRequest request) {
        DictationSubmitResponse data = dictationService.submitSentence(sentenceId, request);
        return ResponseEntity.ok(ApiResponse.success("Chấm điểm thành công", data));
    }
}
