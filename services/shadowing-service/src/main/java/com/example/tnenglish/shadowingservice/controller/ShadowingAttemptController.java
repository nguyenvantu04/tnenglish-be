package com.example.tnenglish.shadowingservice.controller;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.shadowingservice.dto.ShadowingAttemptResponse;
import com.example.tnenglish.shadowingservice.service.ShadowingAttemptService;
import com.example.tnenglish.shadowingservice.service.ShadowingScoringAccessService;
import com.example.tnenglish.shadowingservice.service.ShadowingScoringAccessService.ScoringOptions;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

@RestController
@RequestMapping("/shadowing")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class ShadowingAttemptController {

    ShadowingAttemptService attemptService;
    ShadowingScoringAccessService scoringAccess;

    @GetMapping("/scoring-options")
    public ResponseEntity<ApiResponse<ScoringOptions>> scoringOptions() {
        return ResponseEntity.ok(ApiResponse.success("Công nghệ chấm khả dụng", scoringAccess.options()));
    }

    /**
     * Upload bản ghi shadowing. Trả 201 + attempt PENDING — kết quả chấm điểm
     * (async) đẩy về FE qua STOMP /user/queue/shadowing.
     */
    @PostMapping(value = "/attempts", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<ShadowingAttemptResponse>> submit(
            @RequestParam("sentenceId") Long sentenceId,
            @RequestParam(value = "lessonId", required = false) Long lessonId,
            @RequestPart("audio") MultipartFile audio,
            @RequestParam(value = "durationMs", required = false) Integer durationMs,
            @RequestParam(value = "scorer", defaultValue = "whisper") String scorer) {
        ShadowingAttemptResponse data =
                attemptService.submit(sentenceId, lessonId, audio, durationMs, scorer);
        return ResponseEntity.status(201)
                .body(ApiResponse.success("Đã nhận bản ghi, đang chấm điểm", data));
    }

    @GetMapping("/attempts/{id}")
    public ResponseEntity<ApiResponse<ShadowingAttemptResponse>> getAttempt(@PathVariable Long id) {
        return ResponseEntity.ok(ApiResponse.success("Lấy bản ghi thành công",
                attemptService.getAttempt(id)));
    }

    /** Lịch sử N bản gần nhất của user hiện tại cho một câu. */
    @GetMapping("/attempts")
    public ResponseEntity<ApiResponse<List<ShadowingAttemptResponse>>> getHistory(
            @RequestParam Long sentenceId,
            @RequestParam(defaultValue = "10") int limit) {
        return ResponseEntity.ok(ApiResponse.success("Lấy lịch sử thành công",
                attemptService.getHistory(sentenceId, limit)));
    }

    @DeleteMapping("/attempts/{id}")
    public ResponseEntity<ApiResponse<Void>> deleteAttempt(@PathVariable Long id) {
        attemptService.deleteAttempt(id);
        return ResponseEntity.ok(ApiResponse.success("Đã xóa bản ghi"));
    }
}
