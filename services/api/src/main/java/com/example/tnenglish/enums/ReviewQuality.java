package com.example.tnenglish.enums;

import lombok.Getter;

/**
 * Mức độ trả lời của user khi review từ vựng (theo thuật toán SM-2).
 * Giá trị 0-5 dùng để tính lại easeFactor và interval.
 */
@Getter
public enum ReviewQuality {
    AGAIN(0, "Sai hoàn toàn / quên"),
    HARD(2, "Nhớ khó khăn"),
    GOOD(4, "Nhớ ổn"),
    EASY(5, "Nhớ dễ dàng");

    private final int value;
    private final String displayName;

    ReviewQuality(int value, String displayName) {
        this.value = value;
        this.displayName = displayName;
    }
}
