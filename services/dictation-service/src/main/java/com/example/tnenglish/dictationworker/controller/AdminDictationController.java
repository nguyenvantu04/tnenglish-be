package com.example.tnenglish.dictationworker.controller;

import com.example.tnenglish.dictationworker.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationLessonManualCreateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationLessonUpdateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationStatusUpdateRequest;
import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.dictationworker.dto.response.DictationLessonResponse;
import com.example.tnenglish.dictationworker.dto.response.PageResponse;
import com.example.tnenglish.dictationworker.service.interfaces.DictationService;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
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
    com.example.tnenglish.dictationworker.service.impl.DictationAudioQualityService audioQuality;
    com.example.tnenglish.dictationworker.topics.DictationModuleLessonCreator moduleCreator;

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<DictationLessonResponse>>> list(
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

    @GetMapping("/{id}/audio-quality")
    public ApiResponse<?> audioQuality(@PathVariable long id) {
        return ApiResponse.success("Báo cáo kiểm định căn âm", audioQuality.report(id));
    }

    @GetMapping("/{id}/audio-quality/review")
    public ApiResponse<?> audioReview(@PathVariable long id) {
        return ApiResponse.success("Trạng thái duyệt căn âm",audioQuality.reviewState(id));
    }

    @PostMapping("/{id}/audio-quality/approve")
    public ApiResponse<?> approveAudio(@PathVariable long id,
            @RequestBody com.example.tnenglish.mediacore.AudioQualityReview.Request request,
            org.springframework.security.core.Authentication auth) {
        return ApiResponse.success("Đã lưu duyệt, chưa xuất bản", audioQuality.approve(id, request, resolveReviewer(auth)));
    }

    private static String resolveReviewer(org.springframework.security.core.Authentication auth) {
        if (auth != null && auth.getPrincipal() instanceof org.springframework.security.oauth2.jwt.Jwt jwt) {
            String subject = jwt.getSubject();
            if (subject != null && !subject.isBlank()) {
                return subject;
            }
            String userId = jwt.getClaimAsString("userId");
            if (userId != null && !userId.isBlank()) {
                return userId;
            }
        }
        return auth != null && auth.getName() != null && !auth.getName().isBlank() ? auth.getName() : "admin";
    }

    @PostMapping("/{id}/audio-quality/preview")
    public ApiResponse<?> previewAudioQuality(@PathVariable long id) {
        return ApiResponse.success("Đề xuất căn âm — chưa thay đổi bài học", audioQuality.preview(id));
    }

    @PostMapping("/{id}/audio-quality/sentences/{number}/preview")
    public ApiResponse<?> previewSentenceAudioQuality(@PathVariable long id, @PathVariable int number,
            @RequestBody com.example.tnenglish.mediacore.SentenceAlignmentPreview.Request request) {
        return ApiResponse.success("Đề xuất cho một câu — chưa thay đổi bài học", audioQuality.previewSentence(id, number, request));
    }

    @PostMapping("/{id}/audio-quality/recheck")
    public ApiResponse<?> recheckAudioQuality(@PathVariable long id) {
        return ApiResponse.success("Đã kiểm định mốc đang lưu, không sửa nội dung", audioQuality.recheck(id));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<ApiResponse<Void>> delete(@PathVariable Long id) {
        dictationService.delete(id);
        return ResponseEntity.ok(ApiResponse.success("Xoá vĩnh viễn bài nghe thành công"));
    }

    @PutMapping("/{id}/status")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> updateStatus(
            @PathVariable Long id,
            @RequestBody @Valid DictationStatusUpdateRequest request) {
        DictationLessonResponse data = dictationService.updateStatus(id, request.status());
        return ResponseEntity.ok(ApiResponse.success("Cập nhật trạng thái thành công", data));
    }

    @PostMapping(value = "/audio", consumes = org.springframework.http.MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<DictationLessonResponse>> createAudio(
            @RequestParam("file") org.springframework.web.multipart.MultipartFile file,
            @RequestParam String title,
            @RequestParam(required = false) com.example.tnenglish.dictationworker.enums.Level level,
            @RequestParam(required = false) Long categoryId,
            @RequestParam(required = false) Long topicId) {
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.success(
                "Đã nhận audio để xử lý", moduleCreator.audio(file, title, level, categoryId, topicId)));
    }

    @PostMapping("/auto")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> createAuto(
            @RequestBody @Valid DictationLessonAutoCreateRequest request,
            @RequestParam(required = false) Long topicId) {
        DictationLessonResponse data = moduleCreator.youtube(request, topicId);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo bài nghe tự động thành công", data));
    }

    @PostMapping("/manual")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> createManual(
            @RequestBody @Valid DictationLessonManualCreateRequest request,
            @RequestParam(required = false) Long topicId) {
        DictationLessonResponse data = moduleCreator.manual(request, topicId);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo bài nghe thủ công thành công", data));
    }

    @PostMapping(value = "/{id}/audio", consumes = org.springframework.http.MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<DictationLessonResponse>> uploadManualLessonAudio(
            @PathVariable Long id,
            @RequestParam("file") org.springframework.web.multipart.MultipartFile file) {
        DictationLessonResponse data = dictationService.uploadManualLessonAudio(id, file);
        return ResponseEntity.ok(ApiResponse.success("Tải lên audio bài nghe thành công", data));
    }

    @PostMapping(value = "/{id}/thumbnail", consumes = org.springframework.http.MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<DictationLessonResponse>> uploadLessonThumbnail(
            @PathVariable Long id,
            @RequestParam("file") org.springframework.web.multipart.MultipartFile file) {
        DictationLessonResponse data = dictationService.uploadLessonThumbnail(id, file);
        return ResponseEntity.ok(ApiResponse.success("Tải lên ảnh bìa bài nghe thành công", data));
    }

    @DeleteMapping("/{id}/thumbnail")
    public ResponseEntity<ApiResponse<DictationLessonResponse>> clearLessonThumbnail(
            @PathVariable Long id) {
        DictationLessonResponse data = dictationService.clearLessonThumbnail(id);
        return ResponseEntity.ok(ApiResponse.success("Đã xóa ảnh bìa bài nghe", data));
    }

    @PostMapping(value = "/{id}/sentence-audio", consumes = org.springframework.http.MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<java.util.Map<String, Object>>> uploadManualSentenceAudio(
            @PathVariable Long id,
            @RequestParam("file") org.springframework.web.multipart.MultipartFile file) {
        java.util.Map<String, Object> data = dictationService.uploadManualSentenceAudio(id, file);
        return ResponseEntity.ok(ApiResponse.success("Tải lên audio câu thành công", data));
    }
}
