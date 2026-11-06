package com.example.tnenglish.vocabularyservice.catalog;

import com.example.tnenglish.vocabularyservice.catalog.domain.AccessDecision;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessPlan;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessRequest;
import com.example.tnenglish.vocabularyservice.catalog.domain.CatalogAccessPolicy;
import com.example.tnenglish.vocabularyservice.catalog.domain.ContentKind;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class CatalogAccessPolicyTest {
    private final CatalogAccessPolicy policy = new CatalogAccessPolicy();

    @Test
    void publishedMetadataIsPublicEvenWhenPremium() {
        AccessDecision decision = policy.decide(request(
                true, true, AccessPlan.PREMIUM, ContentKind.METADATA, false,
                Learner.anonymous(), EntitlementLookup.NOT_CONSULTED));
        assertThat(decision).isEqualTo(AccessDecision.ALLOW);
    }

    @Test
    void unpublishedLooksMissingUnlessAdminView() {
        assertThat(policy.decide(request(
                true, false, AccessPlan.FREE, ContentKind.METADATA, false,
                Learner.anonymous(), EntitlementLookup.NOT_CONSULTED)))
                .isEqualTo(AccessDecision.NOT_FOUND);
        assertThat(policy.decide(request(
                true, false, AccessPlan.FREE, ContentKind.PROTECTED, true,
                new Learner(true, "admin", true), EntitlementLookup.NOT_CONSULTED)))
                .isEqualTo(AccessDecision.ALLOW);
    }

    @Test
    void protectedContentRequiresLoginBeforePremiumDecision() {
        assertThat(policy.decide(request(
                true, true, AccessPlan.FREE, ContentKind.PROTECTED, false,
                Learner.anonymous(), EntitlementLookup.NOT_CONSULTED)))
                .isEqualTo(AccessDecision.AUTH_REQUIRED);
    }

    @Test
    void entitlementFailureIsNotPremiumDenial() {
        Learner user = new Learner(true, "u1", false);
        assertThat(policy.decide(request(
                true, true, AccessPlan.PREMIUM, ContentKind.PROTECTED, false,
                user, EntitlementLookup.UNAVAILABLE)))
                .isEqualTo(AccessDecision.ENTITLEMENT_UNAVAILABLE);
        assertThat(policy.decide(request(
                true, true, AccessPlan.PREMIUM, ContentKind.PROTECTED, false,
                user, EntitlementLookup.NOT_CONSULTED)))
                .isEqualTo(AccessDecision.ENTITLEMENT_UNAVAILABLE);
        assertThat(policy.decide(request(
                true, true, AccessPlan.PREMIUM, ContentKind.PROTECTED, false,
                user, EntitlementLookup.NOT_PREMIUM)))
                .isEqualTo(AccessDecision.PREMIUM_REQUIRED);
        assertThat(policy.decide(request(
                true, true, AccessPlan.PREMIUM, ContentKind.PROTECTED, false,
                user, EntitlementLookup.ABSENT)))
                .isEqualTo(AccessDecision.ACCOUNT_NOT_FOUND);
        assertThat(policy.decide(request(
                true, true, AccessPlan.PREMIUM, ContentKind.PROTECTED, false,
                user, EntitlementLookup.DEACTIVATED)))
                .isEqualTo(AccessDecision.ACCOUNT_DEACTIVATED);
    }

    @Test
    void adminBypassesPremiumButMissingResourceStaysNotFound() {
        assertThat(policy.decide(request(
                true, true, AccessPlan.PREMIUM, ContentKind.PROTECTED, false,
                new Learner(true, "admin", true), EntitlementLookup.NOT_CONSULTED)))
                .isEqualTo(AccessDecision.ALLOW);
        assertThat(policy.decide(request(
                false, false, AccessPlan.PREMIUM, ContentKind.PROTECTED, true,
                new Learner(true, "admin", true), EntitlementLookup.PREMIUM)))
                .isEqualTo(AccessDecision.NOT_FOUND);
    }

    private static AccessRequest request(
            boolean exists,
            boolean published,
            AccessPlan plan,
            ContentKind kind,
            boolean adminView,
            Learner learner,
            EntitlementLookup lookup) {
        return new AccessRequest(exists, published, plan, kind, adminView, learner, lookup);
    }
}
