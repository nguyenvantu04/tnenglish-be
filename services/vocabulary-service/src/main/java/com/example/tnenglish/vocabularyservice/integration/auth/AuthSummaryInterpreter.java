package com.example.tnenglish.vocabularyservice.integration.auth;

import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.fasterxml.jackson.databind.JsonNode;

/**
 * Không biến lỗi mạng, body rỗng hoặc timeout thành "không premium".
 * 404/deactivated là kết quả tài khoản, khác với dependency unavailable.
 */
public final class AuthSummaryInterpreter {
    public EntitlementLookup interpret(int status, JsonNode body, boolean transportFailure) {
        if (transportFailure || status == 0 || status == 401 || status == 403 || status >= 500) {
            return EntitlementLookup.UNAVAILABLE;
        }
        if (status == 404) {
            return EntitlementLookup.ABSENT;
        }
        if (status != 200 || body == null || body.isNull() || body.isMissingNode()) {
            return EntitlementLookup.UNAVAILABLE;
        }
        JsonNode data = body.has("data") ? body.get("data") : body;
        if (data == null || data.isNull() || data.isMissingNode() || data.isEmpty()) {
            return EntitlementLookup.UNAVAILABLE;
        }
        if (data.path("deactivated").asBoolean(false)) {
            return EntitlementLookup.DEACTIVATED;
        }
        if (data.path("premiumActive").asBoolean(false)) {
            return EntitlementLookup.PREMIUM;
        }
        return EntitlementLookup.NOT_PREMIUM;
    }
}
