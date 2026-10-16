package com.example.tnenglish.dto.response;

import java.util.List;

public record BulkActionResponse(
        int totalRequested,
        int successCount,
        List<String> errors
) {
}
