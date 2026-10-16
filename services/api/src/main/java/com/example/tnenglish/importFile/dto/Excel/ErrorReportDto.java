package com.example.tnenglish.importFile.dto.Excel;

import com.alibaba.excel.annotation.ExcelProperty;
import lombok.Data;

@Data
public class ErrorReportDto {
    @ExcelProperty("word")
    private String word;

    @ExcelProperty("meaning")
    private String meaning;

    @ExcelProperty("pronunciation")
    private String pronunciation;

    @ExcelProperty("example_sentence")
    private String exampleSentence;

    @ExcelProperty("audio_url")
    private String audioUrl;

    @ExcelProperty("image_url")
    private String imageUrl;

    @ExcelProperty("level")
    private String level;

    @ExcelProperty("part_of_speech")
    private String partOfSpeech;

    @ExcelProperty("Lỗi")
    private String errorMessage;
}
