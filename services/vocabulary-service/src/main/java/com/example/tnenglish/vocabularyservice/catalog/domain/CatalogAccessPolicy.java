package com.example.tnenglish.vocabularyservice.catalog.domain;

/**
 * Policy thuần. Metadata đã publish thì công khai. Nội dung từ/nhóm từ thì login,
 * và Premium do entitlement quyết định. Null entitlement không được coi là mất Premium.
 */
public final class CatalogAccessPolicy {

    public AccessDecision decide(AccessRequest request) {
        if (!request.resourceExists()) {
            return AccessDecision.NOT_FOUND;
        }
        if (!request.published() && !request.adminView()) {
            return AccessDecision.NOT_FOUND;
        }
        if (request.kind() == ContentKind.METADATA) {
            return AccessDecision.ALLOW;
        }
        if (!request.learner().authenticated()) {
            return AccessDecision.AUTH_REQUIRED;
        }
        if (request.plan() != AccessPlan.PREMIUM || request.learner().admin()) {
            return AccessDecision.ALLOW;
        }
        return switch (request.entitlement()) {
            case PREMIUM -> AccessDecision.ALLOW;
            case NOT_PREMIUM -> AccessDecision.PREMIUM_REQUIRED;
            case DEACTIVATED -> AccessDecision.ACCOUNT_DEACTIVATED;
            case ABSENT -> AccessDecision.ACCOUNT_NOT_FOUND;
            case UNAVAILABLE, NOT_CONSULTED -> AccessDecision.ENTITLEMENT_UNAVAILABLE;
        };
    }
}
