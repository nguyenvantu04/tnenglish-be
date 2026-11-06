package com.example.tnenglish.vocabularyservice.integration.internal;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.OverviewResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.Clock;
import java.time.Instant;

@RestController
@RequestMapping("/internal/vocabulary")
@PreAuthorize("hasRole('INTERNAL_SERVICE')")
public class VocabularyInternalStatsController {
    private final CatalogQueryService catalog;
    private final Clock clock;

    public VocabularyInternalStatsController(CatalogQueryService catalog, Clock clock) {
        this.catalog = catalog;
        this.clock = clock;
    }

    @GetMapping("/stats/overview")
    public ResponseEntity<ApiResponse<OverviewResponse>> overview() {
        return ResponseEntity.ok(ApiResponse.success(
                "Thống kê vocabulary",
                catalog.overview(Instant.now(clock))));
    }
}
