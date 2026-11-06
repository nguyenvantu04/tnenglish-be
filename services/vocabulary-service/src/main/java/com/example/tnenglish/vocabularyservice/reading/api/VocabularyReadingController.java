package com.example.tnenglish.vocabularyservice.reading.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.CreateReadingJobRequest;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.GradeReadingRequest;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.GradeReadingResponse;
import com.example.tnenglish.vocabularyservice.reading.api.ReadingDtos.ReadingExerciseResponse;
import com.example.tnenglish.vocabularyservice.reading.application.ReadingService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/vocabulary/me")
public class VocabularyReadingController {

    private final ReadingService readingService;

    public VocabularyReadingController(ReadingService readingService) {
        this.readingService = readingService;
    }

    @PostMapping("/reading-jobs")
    public ResponseEntity<ApiResponse<ReadingExerciseResponse>> createJob(
            @RequestBody CreateReadingJobRequest request) {
        Learner learner = Learner.fromSecurityContext();
        ReadingExerciseResponse data = readingService.createExercise(learner, request);
        return ResponseEntity.ok(ApiResponse.success("Tạo bài đọc thành công", data));
    }

    @GetMapping("/reading-exercises/{id}")
    public ResponseEntity<ApiResponse<ReadingExerciseResponse>> getExercise(
            @PathVariable String id) {
        Learner learner = Learner.fromSecurityContext();
        ReadingExerciseResponse data = readingService.getExercise(learner, id);
        return ResponseEntity.ok(ApiResponse.success("Lấy bài đọc thành công", data));
    }

    @PostMapping("/reading-exercises/{id}/grade")
    public ResponseEntity<ApiResponse<GradeReadingResponse>> gradeExercise(
            @PathVariable String id,
            @RequestBody GradeReadingRequest request) {
        Learner learner = Learner.fromSecurityContext();
        GradeReadingResponse data = readingService.gradeExercise(learner, id, request);
        return ResponseEntity.ok(ApiResponse.success("Chấm điểm bài đọc thành công", data));
    }
}
