package com.example.tnenglish.dictationworker.controller;

import com.example.tnenglish.dictationworker.dto.request.DictationSubmitRequest;
import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.dictationworker.dto.response.DictationLessonResponse;
import com.example.tnenglish.dictationworker.dto.response.DictationSubmitResponse;
import com.example.tnenglish.dictationworker.dto.response.PageResponse;
import com.example.tnenglish.dictationworker.dto.response.RelatedDictationLessonResponse;
import com.example.tnenglish.dictationworker.dto.response.ShadowingSentenceDetailResponse;
import com.example.tnenglish.dictationworker.service.interfaces.DictationService;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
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

    /**
     * Chi tiết một câu kèm transcript + trạng thái bài học — public để microservice
     * shadowing-service gọi khi lấy đề bài chấm điểm (service-to-service).
     */
    @GetMapping("/sentences/{sentenceId}")
    public ResponseEntity<ApiResponse<ShadowingSentenceDetailResponse>> getSentence(
            @PathVariable Long sentenceId) {
        ShadowingSentenceDetailResponse data = dictationService.getSentenceForShadowing(sentenceId);
        return ResponseEntity.ok(ApiResponse.success("Lấy câu thành công", data));
    }

    /** Nội dung bài học cho chế độ shadowing: transcript + mốc từ HIỆN ĐẦY ĐỦ mọi câu. */
    @GetMapping("/{id}/shadowing-content")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> getShadowingContent(@PathVariable Long id) {
        DictationLessonResponse data = dictationService.getShadowingContent(id);
        return ResponseEntity.ok(ApiResponse.success("Lấy nội dung shadowing thành công", data));
    }

    @PostMapping("/sentences/{sentenceId}/submit")
    public ResponseEntity<ApiResponse<DictationSubmitResponse>> submit(
            @PathVariable Long sentenceId,
            @RequestBody @Valid DictationSubmitRequest request) {
        DictationSubmitResponse data = dictationService.submitSentence(sentenceId, request);
        return ResponseEntity.ok(ApiResponse.success("Chấm điểm thành công", data));
    }

    @PostMapping("/{id}/reset")
    public ResponseEntity<ApiResponse<Void>> resetProgress(@PathVariable Long id) {
        dictationService.resetProgress(id);
        return ResponseEntity.ok(ApiResponse.success("Đặt lại tiến độ thành công"));
    }
}
