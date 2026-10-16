package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.PartOfSpeech;
import jakarta.validation.constraints.Size;

public record VocabularyUpdateRequest(
        @Size(max = 100, message = "Từ vựng tối đa 100 ký tự")
        String word,

        @Size(max = 255, message = "Nghĩa tối đa 255 ký tự")
        String meaning,

        @Size(max = 255, message = "Phiên âm tối đa 255 ký tự")
        String pronunciation,

        @Size(max = 1000, message = "Câu ví dụ tối đa 1000 ký tự")
        String exampleSentence,

        String audioUrl,

        String imageUrl,

        PartOfSpeech partOfSpeech,

        Level level,

        Long wordSetId
) {
}
