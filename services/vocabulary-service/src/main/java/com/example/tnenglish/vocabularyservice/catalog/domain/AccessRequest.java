package com.example.tnenglish.vocabularyservice.catalog.domain;

public record AccessRequest(
        boolean resourceExists,
        boolean published,
        AccessPlan plan,
        ContentKind kind,
        boolean adminView,
        Learner learner,
        EntitlementLookup entitlement) {
}
