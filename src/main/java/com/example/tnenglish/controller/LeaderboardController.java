package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.WeeklyLeaderboardResponse;
import com.example.tnenglish.service.interfaces.LeaderboardService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/me/leaderboard")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class LeaderboardController {

    LeaderboardService leaderboardService;

    @GetMapping("/weekly")
    public ResponseEntity<ApiResponse<WeeklyLeaderboardResponse>> getWeeklyLeaderboard(
            @RequestParam(defaultValue = "5") int limit
    ) {
        WeeklyLeaderboardResponse data = leaderboardService.getWeeklyLeaderboard(limit);
        return ResponseEntity.ok(ApiResponse.success("Lấy bảng xếp hạng tuần thành công", data));
    }
}
