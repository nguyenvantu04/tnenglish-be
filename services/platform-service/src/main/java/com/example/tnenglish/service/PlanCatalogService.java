package com.example.tnenglish.service;

import com.example.tnenglish.ai.AiAllowanceService;
import com.example.tnenglish.config.PremiumPackageProperties;
import com.example.tnenglish.enums.PremiumPackage;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.List;

/** Commercial read model uses the same configured prices and allowance policies as enforcement. */
@Service
public class PlanCatalogService {
    public record Offer(String packageType, long months, long amountVnd) {}
    public record Benefit(String feature, String plan, String unit, String period, String timezone,
                          Integer limit, String state, long revision) {}
    public record Catalog(String version, String currency, String durationUnit, String timezone,
                          String allowanceMode, List<Offer> offers, List<Benefit> benefits) {}
    private final PremiumPackageProperties prices;
    private final AiAllowanceService allowances;
    private final ObjectMapper json;

    public PlanCatalogService(PremiumPackageProperties prices, AiAllowanceService allowances, ObjectMapper json) {
        this.prices = prices;
        this.allowances = allowances;
        this.json = json;
    }

    public Catalog catalog() {
        var offers = java.util.Arrays.stream(PremiumPackage.values())
                .map(type -> new Offer(type.name(), type.getMonths(), prices.amountFor(type))).toList();
        if (offers.stream().anyMatch(offer -> offer.amountVnd() <= 0))
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "PLAN_CATALOG_UNAVAILABLE");
        var benefits = allowances.policies().stream()
                .sorted(Comparator.comparing(AiAllowanceService.Policy::feature).thenComparing(AiAllowanceService.Policy::plan))
                .map(policy -> {
                    Integer limit = policy.dailyLimit() == null ? policy.baseline() : policy.dailyLimit();
                    return new Benefit(policy.feature(), policy.plan(), "speaking.practice".equals(policy.feature()) ? "SECONDS" : "OPERATIONS",
                            "DAY", policy.timezone(), limit, limit == null ? "BASELINE_UNKNOWN" : "AVAILABLE", policy.revision());
                }).toList();
        if (benefits.size() != AiAllowanceService.ZONES.size() * 2)
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "PLAN_CATALOG_INCOMPLETE");
        String version;
        try {
            version = "current-" + HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(json.writeValueAsString(List.of(offers, benefits)).getBytes(StandardCharsets.UTF_8)));
        } catch (Exception ex) { throw new IllegalStateException("Cannot version plan catalog", ex); }
        // Compatibility release: no invented monthly entitlement or silent period/price migration.
        return new Catalog(version, "VND", "CALENDAR_MONTH", "Asia/Ho_Chi_Minh", "CURRENT_DAILY_LIMITS", offers, benefits);
    }

    public String snapshot(Catalog catalog) {
        try { return json.writeValueAsString(catalog); }
        catch (Exception ex) { throw new IllegalStateException("Cannot snapshot plan catalog", ex); }
    }
}
