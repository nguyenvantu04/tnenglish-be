package com.example.tnenglish.controller;

import com.example.tnenglish.ai.AiAllowanceService;
import com.example.tnenglish.service.PlanCatalogService;
import com.example.tnenglish.util.CurrentUserProvider;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.LinkedHashMap;
import java.util.Map;

/** JWT-scoped read-only API. No user-id parameter, audit history, provider calls or checkout side effects. */
@RestController
@RequestMapping("/premium")
public class PlanUsageController {
    private final PlanCatalogService catalog;
    private final AiAllowanceService allowances;
    private final CurrentUserProvider current;

    public PlanUsageController(PlanCatalogService catalog, AiAllowanceService allowances, CurrentUserProvider current) {
        this.catalog = catalog; this.allowances = allowances; this.current = current;
    }

    @GetMapping("/catalog")
    public ResponseEntity<?> catalog() {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(catalog.catalog());
    }

    @GetMapping("/usage")
    public ResponseEntity<?> usage() {
        String user = current.getCurrentUserId();
        // One fresh identity snapshot; no administrator audit query or provider call.
        var allowance = allowances.self(user);
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("plan", allowance.get("plan"));
        body.put("premiumExpiresAt", allowance.get("premiumExpiresAt"));
        body.put("observedAt", allowance.get("observedAt"));
        body.put("features", allowance.get("features"));
        body.put("mode", "CURRENT_DAILY_LIMITS");
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
    }
}
