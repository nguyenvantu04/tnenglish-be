package com.example.tnenglish.vocabularyservice.integration.auth;

import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;

public interface AuthEntitlementClient {
    EntitlementLookup lookup(String userId);
}
