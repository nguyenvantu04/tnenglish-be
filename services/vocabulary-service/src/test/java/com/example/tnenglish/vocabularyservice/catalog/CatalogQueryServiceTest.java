package com.example.tnenglish.vocabularyservice.catalog;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CategoryRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordSetRecord;
import com.example.tnenglish.vocabularyservice.catalog.domain.CatalogAccessPolicy;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;

import java.time.Instant;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class CatalogQueryServiceTest {
    private final InMemoryCatalogStore store = new InMemoryCatalogStore();
    private final CountingEntitlementClient entitlements = new CountingEntitlementClient();
    private final CatalogQueryService service =
            new CatalogQueryService(store, entitlements, new CatalogAccessPolicy());

    @BeforeEach
    void seed() {
        CategoryRecord ielts = new CategoryRecord(1, "IELTS", "ielts", null, Instant.EPOCH, Instant.EPOCH);
        store.addCategory(ielts);
        store.addCollection(collection(1, "Free set", "free-set", "FREE", true, ielts));
        store.addCollection(collection(2, "Premium set", "premium-set", "PREMIUM", true, ielts));
        store.addCollection(collection(3, "Draft", "draft-set", "FREE", false, ielts));
        store.addWordSet(wordSet(10, 1, "Free unit", true, "FREE"));
        store.addWordSet(wordSet(20, 2, "Premium unit", true, "PREMIUM"));
        store.addWord(word(100, 10, 1, "apple", "qua tao", true, "FREE", null));
        store.addWord(word(200, 20, 2, "secretapple", "bi mat", true, "PREMIUM", "[\"secretapple\"]"));
        store.setProgress(4, 1);
    }

    @AfterEach
    void clearSecurity() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void publicCollectionHidesUnpublishedAndWordBodies() {
        var page = service.listCollections(null, null, null, 0, 20, false);
        assertThat(page.items()).extracting(item -> item.slug()).containsExactly("free-set", "premium-set");
        assertThat(page.items().get(1).totalWords()).isEqualTo(1);
        String json = page.items().toString();
        assertThat(json).doesNotContain("secretapple");
        assertThatThrownBy(() -> service.collectionBySlug("draft-set"))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
    }

    @Test
    void premiumWordRequiresEntitlementOnceAndDoesNotLeakOnDenial() {
        login("user-1", "USER");
        entitlements.next = EntitlementLookup.NOT_PREMIUM;
        assertThatThrownBy(() -> service.word(200, false))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.PREMIUM_REQUIRED);
        assertThat(entitlements.calls).isEqualTo(1);
        entitlements.calls = 0;
        entitlements.next = EntitlementLookup.UNAVAILABLE;
        assertThatThrownBy(() -> service.listWords(20L, null, null, 0, 20, false))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.ENTITLEMENT_UNAVAILABLE);
        assertThat(entitlements.calls).isEqualTo(1);
    }

    @Test
    void premiumUserSeesWordButNotAnswerKey() {
        login("user-1", "USER");
        entitlements.next = EntitlementLookup.PREMIUM;
        var word = service.word(200, false);
        assertThat(word.word()).isEqualTo("secretapple");
        assertThat(word.acceptedAnswers()).isNull();
        assertThat(entitlements.calls).isEqualTo(1);
    }

    @Test
    void keywordSearchCallsEntitlementOnceAndOmitsPremiumWhenDenied() {
        login("user-1", "USER");
        entitlements.next = EntitlementLookup.NOT_PREMIUM;
        var page = service.listWords(null, null, "app", 0, 20, false);
        assertThat(page.items()).extracting(item -> item.word()).containsExactly("apple");
        assertThat(entitlements.calls).isEqualTo(1);
    }

    @Test
    void overviewFailureIsNotZeroSuccess() {
        store.setFailOverview(true);
        assertThatThrownBy(() -> service.overview(Instant.EPOCH))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.DEPENDENCY_UNAVAILABLE);
    }

    @Test
    void keywordSearchFailsClosedForDeactivatedAndAbsent() {
        login("user-1", "USER");
        entitlements.next = EntitlementLookup.DEACTIVATED;
        assertThatThrownBy(() -> service.listWords(null, null, "app", 0, 20, false))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.ACCOUNT_DEACTIVATED);
        entitlements.next = EntitlementLookup.ABSENT;
        assertThatThrownBy(() -> service.listWords(null, null, "app", 0, 20, false))
                .extracting(ex -> ((AppException) ex).getErrorCode())
                .isEqualTo(VocabularyErrorCode.ACCOUNT_NOT_FOUND);
    }

    @Test
    void adminSeesDraftWithoutCallingAuth() {
        login("admin", "ADMIN");
        var draft = service.collection(3, true);
        assertThat(draft.slug()).isEqualTo("draft-set");
        assertThat(entitlements.calls).isZero();
    }

    private static void login(String userId, String role) {
        var auth = new UsernamePasswordAuthenticationToken(
                userId, null, List.of(new SimpleGrantedAuthority("ROLE_" + role)));
        SecurityContextHolder.getContext().setAuthentication(auth);
    }

    private static CollectionRecord collection(
            long id, String name, String slug, String plan, boolean published, CategoryRecord category) {
        return new CollectionRecord(
                id, name, slug, "desc", null, "B1", plan, published, (int) id, null, 1,
                List.of(category), 1, 1, Instant.EPOCH, Instant.EPOCH);
    }

    private static WordSetRecord wordSet(
            long id, long collectionId, String name, boolean published, String plan) {
        return new WordSetRecord(
                id, name, null, collectionId, "set", published, plan, 1, null, null, null, null,
                1, Instant.EPOCH, Instant.EPOCH);
    }

    private static WordRecord word(
            long id, long wordSetId, long collectionId, String word, String meaning,
            boolean published, String plan, String answers) {
        return new WordRecord(
                id, word, meaning, null, null, null, null, "NOUN", "B1", wordSetId, "unit",
                collectionId, "set", published, plan, null, null, null, null, null, null, null,
                answers, null, 1, Instant.EPOCH, Instant.EPOCH);
    }

    private static final class CountingEntitlementClient implements AuthEntitlementClient {
        private EntitlementLookup next = EntitlementLookup.NOT_PREMIUM;
        private int calls;

        @Override
        public EntitlementLookup lookup(String userId) {
            calls++;
            return next;
        }
    }
}
