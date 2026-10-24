package com.example.tnenglish.dictationworker.dto.response;

import com.example.tnenglish.dictationworker.enums.Level;

/**
 * Thẻ gợi ý bài học CÙNG CHỦ ĐỀ (bản gọn: ảnh + tiêu đề + độ khó).
 *
 * <p>Dùng cho tab "Gợi ý bài học" ở panel phải trang luyện dictation.
 */
public record RelatedDictationLessonResponse(
        Long id,
        String title,
        Level level,
        String thumbnailUrl
) {
}
