package com.example.tnenglish.vocabularyservice.catalog.domain;

public enum AccessPlan {
    FREE,
    PREMIUM;

    /** Giá trị lạ fail-closed thành PREMIUM để không mở nội dung nhầm. */
    public static AccessPlan fromStored(String value) {
        if ("FREE".equals(value)) {
            return FREE;
        }
        return PREMIUM;
    }
}
