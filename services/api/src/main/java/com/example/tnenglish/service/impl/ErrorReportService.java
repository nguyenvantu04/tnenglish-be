package com.example.tnenglish.service.impl;

import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@Service
public class ErrorReportService {
    private static final Duration REPORT_TTL = Duration.ofMinutes(30);

    private final Map<String, ErrorReport> errorReports = new ConcurrentHashMap<>();

    public String saveErrorReport(Long wordSetId, byte[] fileContent) {
        cleanupExpiredReports();
        if (wordSetId == null || fileContent == null || fileContent.length == 0) {
            return null;
        }

        String reportId = UUID.randomUUID().toString();
        errorReports.put(reportId, new ErrorReport(wordSetId, fileContent, Instant.now().plus(REPORT_TTL)));
        return reportId;
    }

    public synchronized byte[] consumeErrorReport(Long wordSetId, String reportId) {
        cleanupExpiredReports();
        ErrorReport report = errorReports.get(reportId);
        if (report == null || isExpired(report) || !Objects.equals(report.wordSetId(), wordSetId)) {
            return null;
        }

        errorReports.remove(reportId);
        return report.fileContent();
    }

    private void cleanupExpiredReports() {
        Instant now = Instant.now();
        errorReports.entrySet().removeIf(entry -> !entry.getValue().expiresAt().isAfter(now));
    }

    private boolean isExpired(ErrorReport report) {
        return !report.expiresAt().isAfter(Instant.now());
    }

    private record ErrorReport(Long wordSetId, byte[] fileContent, Instant expiresAt) {
    }
}
