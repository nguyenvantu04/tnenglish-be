package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.PremiumPackage;
import jakarta.validation.constraints.NotNull;

public record PremiumRegisterRequest(
        @NotNull(message = "Gói Premium không được để trống")
        PremiumPackage packageType,
        @jakarta.validation.constraints.Size(max = 80) String catalogVersion
) {
    /** Compatibility for in-process callers; HTTP checkout requires the displayed catalog version. */
    public PremiumRegisterRequest(PremiumPackage packageType) { this(packageType, null); }
}
