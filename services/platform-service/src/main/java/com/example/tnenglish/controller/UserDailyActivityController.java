package com.example.tnenglish.controller;

import com.example.tnenglish.dto.request.StudyMinutesRequest;
import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.DailyActivityResponse;
import com.example.tnenglish.dto.response.StreakResponse;
import com.example.tnenglish.service.interfaces.UserDailyActivityService;
import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;


@RestController
@RequestMapping("/me/daily-activities")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class UserDailyActivityController {

    UserDailyActivityService dailyActivityService;

    @GetMapping("/today")
    public ResponseEntity<ApiResponse<DailyActivityResponse>> getToday() {
        DailyActivityResponse data = dailyActivityService.getToday();
        return ResponseEntity.ok(ApiResponse.success("Lấy hoạt động hôm nay thành công", data));
    }

    @PostMapping("/check-in")
    public ResponseEntity<ApiResponse<DailyActivityResponse>> checkInToday() {
        DailyActivityResponse data = dailyActivityService.checkInToday();
        return ResponseEntity.ok(ApiResponse.success("Điểm danh hôm nay thành công", data));
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<DailyActivityResponse>>> getHistory(
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        List<DailyActivityResponse> data = dailyActivityService.getHistory(from, to);
        return ResponseEntity.ok(ApiResponse.success("Lấy lịch sử hoạt động thành công", data));
    }

    @GetMapping("/streak")
    public ResponseEntity<ApiResponse<StreakResponse>> getStreak() {
        int streak = dailyActivityService.getCurrentStreak();
        return ResponseEntity.ok(ApiResponse.success("Lấy streak thành công", new StreakResponse(streak)));
    }

    @PostMapping("/study-minutes")
    public ResponseEntity<ApiResponse<DailyActivityResponse>> addStudyMinutes(
            @RequestBody @Valid StudyMinutesRequest request) {
        DailyActivityResponse data = dailyActivityService.addStudyMinutes(request.minutes());
        return ResponseEntity.ok(ApiResponse.success("Cập nhật thời gian học thành công", data));
    }
}
