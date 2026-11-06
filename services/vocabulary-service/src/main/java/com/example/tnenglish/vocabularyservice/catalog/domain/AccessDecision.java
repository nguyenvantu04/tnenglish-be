package com.example.tnenglish.vocabularyservice.catalog.domain;

public enum AccessDecision {
    ALLOW,
    NOT_FOUND,
    AUTH_REQUIRED,
    PREMIUM_REQUIRED,
    ENTITLEMENT_UNAVAILABLE,
    ACCOUNT_DEACTIVATED,
    ACCOUNT_NOT_FOUND
}
