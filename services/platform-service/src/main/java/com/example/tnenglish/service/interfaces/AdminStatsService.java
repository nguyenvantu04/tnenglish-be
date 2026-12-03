package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.dto.response.AdminDashboardStatsResponse;

public interface AdminStatsService {

    /** Số liệu tổng quan cho dashboard admin. */
    AdminDashboardStatsResponse getDashboardStats();
}
