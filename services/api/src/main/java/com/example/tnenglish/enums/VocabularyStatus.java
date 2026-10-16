package com.example.tnenglish.enums;

import lombok.Getter;

/**
 * Trạng thái học của một từ vựng đối với mỗi user (spaced repetition).
 * NEW: chưa học lần nào.
 * LEARNING: đang học, chưa qua đủ vòng lặp ban đầu.
 * REVIEWING: đã thuộc, đang trong chu kỳ ôn tập dài hạn.
 * MASTERED: đã thành thạo (interval đủ lớn / streak đúng cao).
 */
@Getter
public enum VocabularyStatus {
    NEW("Chưa học"),
    LEARNING("Đang học"),
    REVIEWING("Đang ôn tập"),
    MASTERED("Đã thuộc");

    private final String displayName;

    VocabularyStatus(String displayName) {
        this.displayName = displayName;
    }
}
