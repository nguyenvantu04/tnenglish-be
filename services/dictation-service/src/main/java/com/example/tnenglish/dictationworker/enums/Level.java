package com.example.tnenglish.dictationworker.enums;

import lombok.Getter;

@Getter
public enum Level {
    A1("Sơ cấp"),
    A2("Cơ bản"),
    B1("Trung cấp"),
    B2("Trung cấp cao"),
    C1("Nâng cao"),
    C2("Thành thạo");

    private final String displayName;

    Level(String displayName) {
        this.displayName = displayName;
    }
}
