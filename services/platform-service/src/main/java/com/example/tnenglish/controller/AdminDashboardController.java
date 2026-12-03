package com.example.tnenglish.controller;

import com.example.tnenglish.dto.response.ApiResponse;
import com.example.tnenglish.dto.response.AdminDashboardStatsResponse;
import com.example.tnenglish.service.interfaces.AdminStatsService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Dashboard admin: số liệu tổng quan toàn hệ thống.
 */
@RestController
@RequestMapping("/admin/dashboard")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@PreAuthorize("hasRole('ADMIN')")
public class AdminDashboardController {

    AdminStatsService adminStatsService;

    @GetMapping("/stats")
    public ResponseEntity<ApiResponse<AdminDashboardStatsResponse>> getStats() {
        AdminDashboardStatsResponse data = adminStatsService.getDashboardStats();
        return ResponseEntity.ok().cacheControl(org.springframework.http.CacheControl.noStore())
                .body(ApiResponse.success("Lấy thống kê dashboard thành công", data));
    }
}
