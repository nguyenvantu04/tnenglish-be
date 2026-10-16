package com.example.tnenglish.dto.response;

import com.example.tnenglish.importFile.dto.Excel.RowError;

import java.util.List;


public record ExcelImportResponse(
        int totalRows,
        int imported,
        int skipped,
        List<RowError> errors,
        String errorDownLoadUrl
) {
}
