package com.example.tnenglish.authservice.dto.request;

import com.example.tnenglish.authservice.enums.PremiumPackage;
import jakarta.validation.constraints.NotNull;

public record AdminPremiumUpdateRequest(
        @NotNull(message = "Gói Premium không được để trống")
        PremiumPackage packageType
) {
}
