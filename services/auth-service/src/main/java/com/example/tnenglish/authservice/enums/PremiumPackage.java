package com.example.tnenglish.authservice.enums;

import lombok.Getter;
import lombok.RequiredArgsConstructor;

@Getter
@RequiredArgsConstructor
public enum PremiumPackage {
    ONE_MONTH(1),
    THREE_MONTHS(3),
    ONE_YEAR(12);

    private final long months;
}
