package com.example.tnenglish.service.interfaces;

import com.example.tnenglish.enums.ReportFormat;

public interface ReportService {

    byte[] generatePremiumRevenueReport(int month, int year, ReportFormat format);
}
