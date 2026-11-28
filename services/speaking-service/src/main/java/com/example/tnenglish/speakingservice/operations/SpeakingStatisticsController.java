package com.example.tnenglish.speakingservice.operations;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.speakingservice.security.SpeakingPermission;
import com.example.tnenglish.speakingservice.security.SpeakingUser;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;

/** Separate read contract; the legacy /statistics endpoint remains compatible. */
@RestController
@RequestMapping("/admin/speaking/statistics")
public class SpeakingStatisticsController {
    private final SpeakingUser users;
    private final SpeakingStatisticsQuery statistics;

    public SpeakingStatisticsController(SpeakingUser users, SpeakingStatisticsQuery statistics) {
        this.users = users;
        this.statistics = statistics;
    }

    @GetMapping("/summary")
    public ApiResponse<Map<String, Object>> summary(
            @RequestParam(defaultValue = "learning") String section,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) UUID scenarioId,
            @RequestParam(required = false) String mode,
            @RequestParam(required = false) String lessonMode,
            @RequestParam(required = false) String purpose,
            @RequestParam(required = false) Integer scenarioVersion) {
        users.requirePermission(SpeakingPermission.OPS_READ);
        return ApiResponse.success("Thống kê tổng quan",
                statistics.summary(new SpeakingStatisticsQuery.Filter(from, to, scenarioId, mode, lessonMode, purpose, scenarioVersion), section));
    }

    @GetMapping("/objectives")
    public ApiResponse<Map<String, Object>> objectives(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) UUID scenarioId,
            @RequestParam(required = false) String mode,
            @RequestParam(required = false) String lessonMode,
            @RequestParam(required = false) Integer scenarioVersion,
            @RequestParam(required = false) String q,
            @RequestParam(defaultValue = "lesson") String sort,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size) {
        users.requirePermission(SpeakingPermission.OPS_READ);
        return ApiResponse.success("Mức độ hoàn thành mục tiêu",
                statistics.objectives(new SpeakingStatisticsQuery.Filter(from, to, scenarioId, mode, lessonMode, "LEARNER", scenarioVersion), q, sort, page, size));
    }

    @GetMapping("/filters")
    public ApiResponse<Map<String, Object>> filters() {
        users.requirePermission(SpeakingPermission.OPS_READ);
        return ApiResponse.success("Bộ lọc thống kê", statistics.filters());
    }
}
