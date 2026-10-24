package com.example.tnenglish.dictationworker.enums;

import lombok.Getter;

@Getter
public enum DictationStatus {
    DRAFT("Nháp"),
    PROCESSING("Đang xử lý"),
    FAILED("Xử lý thất bại"),
    PUBLISHED("Đã xuất bản"),
    @Deprecated
    REVOKED("Đã xóa");

    private final String displayName;

    DictationStatus(String displayName) {
        this.displayName = displayName;
    }
}
