package com.example.tnenglish.vocabularyservice.reading.context;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.reading.context.ContextReadingDtos.*;
import jakarta.validation.Valid;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Bean;
import org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler;
import org.springframework.context.annotation.Profile;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.web.bind.annotation.*;

/** Namespace V2; không đổi contract reading-jobs/reading-exercises của V1. */
@RestController
@RequestMapping("/vocabulary/me/context-reading")
public class ContextReadingController {
    private final ContextReadingService service;
    public ContextReadingController(ContextReadingService service) { this.service = service; }

    @PostMapping("/jobs")
    public ResponseEntity<ApiResponse<JobView>> create(@RequestHeader("Idempotency-Key") String key,
                                                       @Valid @RequestBody CreateRequest request) {
        return response(service.create(Learner.fromSecurityContext(), request, key));
    }
    @GetMapping("/jobs/{id}")
    public ResponseEntity<ApiResponse<JobView>> job(@PathVariable String id) {
        return response(service.getJob(Learner.fromSecurityContext(), id));
    }
    @PostMapping("/jobs/{id}/cancel")
    public ResponseEntity<ApiResponse<JobView>> cancel(@PathVariable String id) {
        return response(service.cancel(Learner.fromSecurityContext(), id));
    }
    @GetMapping("/latest")
    public ResponseEntity<ApiResponse<JobView>> latest(@RequestParam long wordSetId) {
        return response(service.latest(Learner.fromSecurityContext(), wordSetId));
    }
    @GetMapping("/exercises/{id}")
    public ResponseEntity<ApiResponse<ExerciseView>> exercise(@PathVariable String id) {
        return response(service.get(Learner.fromSecurityContext(), id));
    }
    @PostMapping("/exercises/{id}/{operation:draft|assistance|check|reveal}")
    public ResponseEntity<ApiResponse<ExerciseView>> action(@PathVariable String id,
                                                           @PathVariable String operation,
                                                           @Valid @RequestBody ActionRequest request) {
        return response(service.action(Learner.fromSecurityContext(), id, operation, request));
    }
    private <T> ResponseEntity<ApiResponse<T>> response(T data) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(ApiResponse.success("OK", data));
    }
}

@Configuration(proxyBeanMethods = false)
@Profile("!test")
@EnableScheduling
class ContextReadingSchedulingConfiguration {
    // Không trở thành scheduler mặc định cho các tác vụ vocabulary khác.
    @Bean(defaultCandidate = false)
    ThreadPoolTaskScheduler contextReadingScheduler() {
        ThreadPoolTaskScheduler scheduler = new ThreadPoolTaskScheduler();
        scheduler.setPoolSize(1);
        scheduler.setThreadNamePrefix("context-reading-");
        scheduler.setWaitForTasksToCompleteOnShutdown(false);
        return scheduler;
    }
}
