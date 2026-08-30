package com.example.tnenglish.dto.request;

import com.example.tnenglish.enums.PremiumPackage;
import jakarta.validation.constraints.NotNull;

public record AdminPremiumUpdateRequest(
        @NotNull(message = "Gói Premium không được để trống")
        PremiumPackage packageType
) {
}
