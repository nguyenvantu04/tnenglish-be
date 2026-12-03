package com.example.tnenglish.controller;

import com.example.tnenglish.enums.ReportFormat;
import com.example.tnenglish.service.interfaces.ReportService;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/admin/reports")
@PreAuthorize("hasRole('ADMIN')")
@RequiredArgsConstructor
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
public class AdminReportController {

    ReportService reportService;

    @GetMapping("/premium-revenue")
    public ResponseEntity<byte[]> getPremiumRevenueReport(
            @RequestParam int month,
            @RequestParam int year,
            @RequestParam(defaultValue = "PDF") ReportFormat format
    ) {
        byte[] reportBytes = reportService.generatePremiumRevenueReport(month, year, format);
        String fileName = "doanh-thu-premium-" + month + "-" + year;
        return buildFileResponse(reportBytes, fileName, format);
    }

    private ResponseEntity<byte[]> buildFileResponse(byte[] data, String fileName, ReportFormat format) {
        String extension = switch (format) {
            case PDF -> "pdf";
            case XLSX -> "xlsx";
            case CSV -> "csv";
        };

        MediaType mediaType = switch (format) {
            case PDF -> MediaType.APPLICATION_PDF;
            case XLSX -> MediaType.parseMediaType(
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
            case CSV -> MediaType.parseMediaType("text/csv; charset=UTF-8");
        };

        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        "attachment; filename=\"" + fileName + "." + extension + "\"")
                .contentType(mediaType)
                .contentLength(data.length)
                .body(data);
    }
}
