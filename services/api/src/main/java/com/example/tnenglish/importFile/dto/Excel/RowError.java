package com.example.tnenglish.importFile.dto.Excel;




public record RowError(
        WordExcelImportDto wordError,
        String message,
        int rowError
) {
}
