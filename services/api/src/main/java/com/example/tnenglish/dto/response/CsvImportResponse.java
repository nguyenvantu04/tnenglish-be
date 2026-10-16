package com.example.tnenglish.dto.response;

import java.util.List;

/**
 * Kết quả import CSV: số dòng thành công, số dòng bỏ qua, chi tiết lỗi từng dòng.
 */
public record CsvImportResponse(
        int totalRows,
        int imported,
        int skipped,
        List<String> errors
) {
}
