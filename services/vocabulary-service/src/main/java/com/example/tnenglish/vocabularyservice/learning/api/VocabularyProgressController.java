package com.example.tnenglish.vocabularyservice.learning.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.learning.application.ProgressQueryStore;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Clock;
import java.time.Instant;
import java.util.List;

@RestController
@RequestMapping("/vocabulary/me/progress")
public class VocabularyProgressController {

    private final ProgressQueryStore progressStore;
    private final Clock clock;

    public VocabularyProgressController(ProgressQueryStore progressStore, Clock clock) {
        this.progressStore = progressStore;
        this.clock = clock;
    }

    @GetMapping("/stats")
    public ResponseEntity<ApiResponse<ProgressStatsResponse>> stats() {
        Learner learner = Learner.fromSecurityContext();
        if (!learner.authenticated()) {
            return ResponseEntity.ok(ApiResponse.success("Thống kê mặc định", new ProgressStatsResponse(0, 0, 0)));
        }
        Instant cutoff = SessionEngine.endOfToday(clock);
        long learned = progressStore.countLearned(learner.userId());
        long mastered = progressStore.countMastered(learner.userId());
        long dueToday = progressStore.countDue(learner.userId(), cutoff);
        return ResponseEntity.ok(ApiResponse.success("Lấy thống kê tiến độ thành công",
                new ProgressStatsResponse((int) learned, (int) dueToday, (int) mastered)));
    }

    @GetMapping("/learned")
    public ResponseEntity<ApiResponse<PageResponse<LearnedWordResponse>>> learned(
            @RequestParam(required = false) String status,
            @RequestParam(required = false, defaultValue = "RECENT") String sort,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size) {
        Learner learner = Learner.fromSecurityContext();
        PageBounds bounds = PageBounds.parse(page, size);
        if (!learner.authenticated()) {
            return ResponseEntity.ok(ApiResponse.success("Chưa đăng nhập",
                    PageResponse.of(List.of(), bounds, 0)));
        }

        PageResponse<LearnedWordResponse> response = progressStore.findLearned(
                learner.userId(), status, sort, bounds);

        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách từ đã học thành công", response));
    }

    public record ProgressStatsResponse(
            int wordsLearned,
            int dueToday,
            int mastered) {
    }

    public record LearnedWordResponse(
            Long progressId,
            Long vocabularyId,
            String word,
            String meaning,
            String pronunciation,
            String partOfSpeech,
            String status,
            Double easeFactor,
            Integer intervalDays,
            Integer repetitions,
            Instant lastReviewedAt,
            Instant nextReviewAt,
            String collectionName,
            String wordSetName,
            String audioUrl) {
    }
}
