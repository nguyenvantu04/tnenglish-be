package com.example.tnenglish.importFile.dto.Excel;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.util.ArrayList;
import java.util.List;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class ExcelValidationResult {
    private int totalRows;
    private List<WordExcelImportDto> validWords = new ArrayList<>();
    private List<RowError> errors = new ArrayList<>();

}
