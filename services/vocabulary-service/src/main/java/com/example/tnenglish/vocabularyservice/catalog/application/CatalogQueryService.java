package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CategoryRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionFilter;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.MediaAsset;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.OverviewCounts;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.PageSlice;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordFilter;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordSetRecord;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.CategoryResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.CollectionCardResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.MediaMetadataResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.OverviewResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.WordSetResponse;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessDecision;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessPlan;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessRequest;
import com.example.tnenglish.vocabularyservice.catalog.domain.CatalogAccessPolicy;
import com.example.tnenglish.vocabularyservice.catalog.domain.ContentKind;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.List;

@Service
public class CatalogQueryService {

    private final CatalogStore store;
    private final AuthEntitlementClient entitlements;
    private final CatalogAccessPolicy policy;

    public CatalogQueryService(
            CatalogStore store,
            AuthEntitlementClient entitlements,
            CatalogAccessPolicy policy) {
        this.store = store;
        this.entitlements = entitlements;
        this.policy = policy;
    }

    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30, condition = "!#p5")
    public PageResponse<CollectionCardResponse> listCollections(
            String keyword, Long categoryId, String categorySlug, Integer page, Integer size, boolean adminView) {
        return listCollections(keyword, categoryId, categorySlug, page, size, adminView, null);
    }

    public PageResponse<CollectionCardResponse> listCollections(
            String keyword, Long categoryId, String categorySlug, Integer page, Integer size, boolean adminView, Long topicId) {
        return listCollections(keyword, categoryId, categorySlug, page, size, adminView, topicId, null);
    }

    public PageResponse<CollectionCardResponse> listCollections(
            String keyword, Long categoryId, String categorySlug, Integer page, Integer size, boolean adminView, Long topicId, String level) {
        return listCollections(keyword, categoryId, categorySlug, page, size, adminView, topicId, level, null);
    }

    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30, condition = "!#p5")
    public PageResponse<CollectionCardResponse> listCollections(
            String keyword, Long categoryId, String categorySlug, Integer page, Integer size, boolean adminView, Long topicId, String level, String goal) {
        if (goal != null && !java.util.Set.of("GENERAL", "COMMUNICATION", "WORKPLACE", "TOEIC", "IELTS").contains(goal))
            throw new AppException(VocabularyErrorCode.INVALID_PAGE);
        PageBounds bounds = PageBounds.parse(page, size);
        if (topicId != null && topicId <= 0) throw new AppException(VocabularyErrorCode.INVALID_PAGE);
        PageSlice<CollectionRecord> slice = store.collections(
                new CollectionFilter(blank(keyword), categoryId, blank(categorySlug), !adminView, topicId, blank(level), goal),
                bounds.page(),
                bounds.size());
        return PageResponse.of(slice.items().stream().map(this::toCard).toList(), bounds, slice.totalElements());
    }

    public CollectionCardResponse collection(long id, boolean adminView) {
        CollectionRecord record = store.collection(id).orElse(null);
        require(metadataDecision(record != null, record != null && record.published(), adminView));
        return toCard(record);
    }

    public CollectionCardResponse collectionBySlug(String slug) {
        CollectionRecord record = store.collectionBySlug(slug).orElse(null);
        require(metadataDecision(record != null, record != null && record.published(), false));
        return toCard(record);
    }

    public PageResponse<WordSetResponse> listWordSets(long collectionId, Integer page, Integer size) {
        return listWordSets(collectionId, page, size, null);
    }

    public PageResponse<WordSetResponse> listWordSets(long collectionId, Integer page, Integer size, String level) {
        PageBounds bounds = PageBounds.parse(page, size);
        Learner learner = Learner.fromSecurityContext();
        CollectionRecord collection = store.collection(collectionId).orElse(null);
        require(protectedDecision(collection, learner, false));
        PageSlice<WordSetRecord> slice = store.wordSets(collectionId, bounds.page(), bounds.size(), blank(level));
        return PageResponse.of(slice.items().stream().map(this::toWordSet).toList(), bounds, slice.totalElements());
    }

    public WordSetResponse wordSet(long id) {
        Learner learner = Learner.fromSecurityContext();
        WordSetRecord record = store.wordSet(id).orElse(null);
        require(protectedParent(
                record != null,
                record != null && record.collectionPublished(),
                record == null ? null : record.collectionPlan(),
                learner,
                false));
        return toWordSet(record);
    }

    public PageResponse<WordResponse> listWords(
            Long wordSetId, Long collectionId, String keyword, Integer page, Integer size, boolean includeAnswerKeys) {
        PageBounds bounds = PageBounds.parse(page, size);
        Learner learner = Learner.fromSecurityContext();
        String normalized = blank(keyword);
        if (wordSetId == null && collectionId == null && normalized == null) {
            throw new AppException(VocabularyErrorCode.INVALID_PAGE);
        }
        boolean excludePremium = false;
        if (wordSetId != null) {
            WordSetRecord wordSet = store.wordSet(wordSetId).orElse(null);
            require(protectedParent(
                    wordSet != null,
                    wordSet != null && wordSet.collectionPublished(),
                    wordSet == null ? null : wordSet.collectionPlan(),
                    learner,
                    false));
        } else if (collectionId != null) {
            CollectionRecord collection = store.collection(collectionId).orElse(null);
            require(protectedDecision(collection, learner, false));
        } else {
            if (!learner.authenticated()) {
                throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
            }
            if (!learner.admin() && store.anyPremiumMatch(normalized)) {
                EntitlementLookup lookup = entitlements.lookup(learner.userId());
                if (lookup == EntitlementLookup.UNAVAILABLE || lookup == EntitlementLookup.NOT_CONSULTED) {
                    throw new AppException(VocabularyErrorCode.ENTITLEMENT_UNAVAILABLE);
                }
                if (lookup == EntitlementLookup.DEACTIVATED) {
                    throw new AppException(VocabularyErrorCode.ACCOUNT_DEACTIVATED);
                }
                if (lookup == EntitlementLookup.ABSENT) {
                    throw new AppException(VocabularyErrorCode.ACCOUNT_NOT_FOUND);
                }
                excludePremium = lookup != EntitlementLookup.PREMIUM;
            }
        }
        PageSlice<WordRecord> slice = store.words(
                new WordFilter(wordSetId, collectionId, normalized, true, excludePremium),
                bounds.page(),
                bounds.size());
        return PageResponse.of(
                slice.items().stream().map(word -> toWord(word, includeAnswerKeys)).toList(),
                bounds,
                slice.totalElements());
    }

    public WordResponse word(long id, boolean includeAnswerKeys) {
        return word(id, includeAnswerKeys, false);
    }

    public WordResponse word(long id, boolean includeAnswerKeys, boolean adminView) {
        Learner learner = Learner.fromSecurityContext();
        WordRecord record = store.word(id).orElse(null);
        require(protectedParent(
                record != null,
                record != null && record.collectionPublished(),
                record == null ? null : record.collectionPlan(),
                learner,
                adminView));
        return toWord(record, includeAnswerKeys);
    }

    public PageResponse<CategoryResponse> listCategories(String keyword, Integer page, Integer size) {
        PageBounds bounds = PageBounds.parse(page, size);
        PageSlice<CategoryRecord> slice = store.categories(blank(keyword), bounds.page(), bounds.size());
        return PageResponse.of(slice.items().stream().map(this::toCategory).toList(), bounds, slice.totalElements());
    }

    public CategoryResponse category(long id) {
        CategoryRecord record = store.category(id)
                .orElseThrow(() -> new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        return toCategory(record);
    }

    public OverviewResponse overview(Instant asOf) {
        try {
            OverviewCounts counts = store.overview();
            return new OverviewResponse(
                    counts.collectionsTotal(),
                    counts.collectionsPublished(),
                    counts.wordSetsTotal(),
                    counts.wordsTotal(),
                    counts.progressLearnedTotal(),
                    counts.progressMasteredTotal(),
                    counts.categoriesTotal(),
                    asOf,
                    "LIVE");
        } catch (CatalogReadException ex) {
            throw new AppException(VocabularyErrorCode.DEPENDENCY_UNAVAILABLE);
        }
    }

    public MediaMetadataResponse media(String assetId) {
        MediaAsset asset = store.media(assetId)
                .orElseThrow(() -> new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        return new MediaMetadataResponse(asset.assetId(), asset.contentType(), asset.byteSize());
    }

    private AccessDecision protectedDecision(CollectionRecord collection, Learner learner, boolean adminView) {
        if (collection == null) {
            return AccessDecision.NOT_FOUND;
        }
        return protectedParent(true, collection.published(), collection.plan(), learner, adminView);
    }

    private AccessDecision protectedParent(
            boolean exists, boolean published, String plan, Learner learner, boolean adminView) {
        EntitlementLookup lookup = EntitlementLookup.NOT_CONSULTED;
        AccessPlan accessPlan = AccessPlan.fromStored(plan);
        if (exists && (published || adminView) && accessPlan == AccessPlan.PREMIUM
                && learner.authenticated() && !learner.admin()) {
            lookup = entitlements.lookup(learner.userId());
        }
        return policy.decide(new AccessRequest(
                exists, published, accessPlan, ContentKind.PROTECTED, adminView, learner, lookup));
    }

    private AccessDecision metadataDecision(boolean exists, boolean published, boolean adminView) {
        return policy.decide(new AccessRequest(
                exists,
                published,
                AccessPlan.FREE,
                ContentKind.METADATA,
                adminView,
                Learner.anonymous(),
                EntitlementLookup.NOT_CONSULTED));
    }

    private void require(AccessDecision decision) {
        switch (decision) {
            case ALLOW -> {
            }
            case NOT_FOUND -> throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
            case AUTH_REQUIRED -> throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
            case PREMIUM_REQUIRED -> throw new AppException(VocabularyErrorCode.PREMIUM_REQUIRED);
            case ENTITLEMENT_UNAVAILABLE -> throw new AppException(VocabularyErrorCode.ENTITLEMENT_UNAVAILABLE);
            case ACCOUNT_DEACTIVATED -> throw new AppException(VocabularyErrorCode.ACCOUNT_DEACTIVATED);
            case ACCOUNT_NOT_FOUND -> throw new AppException(VocabularyErrorCode.ACCOUNT_NOT_FOUND);
        }
    }

    private boolean canSeePremium(Learner learner, EntitlementLookup lookup) {
        return learner.admin() || lookup == EntitlementLookup.PREMIUM;
    }

    private CollectionCardResponse toCard(CollectionRecord record) {
        return new CollectionCardResponse(
                record.id(),
                record.name(),
                record.slug(),
                record.description(),
                record.thumbnailUrl(),
                record.level(),
                record.plan(),
                record.categories().stream().map(this::toCategory).toList(),
                record.displayOrder(),
                record.published(),
                record.wordSetCount(),
                record.wordCount(),
                record.groupingMode(),
                record.contentVersion(),
                record.createdAt(),
                record.updatedAt());
    }

    private WordSetResponse toWordSet(WordSetRecord record) {
        return new WordSetResponse(
                record.id(),
                record.name(),
                record.description(),
                record.collectionId(),
                record.collectionName(),
                record.displayOrder(),
                record.wordCount(),
                record.groupKey(),
                record.groupLabel(),
                record.groupSortOrder(),
                record.cefrLevel(),
                record.createdAt(),
                record.updatedAt());
    }

    private WordResponse toWord(WordRecord record, boolean includeAnswerKeys) {
        return new WordResponse(
                record.id(),
                record.word(),
                record.meaning(),
                record.pronunciation(),
                record.exampleSentence(),
                record.audioUrl(),
                record.imageUrl(),
                record.partOfSpeech(),
                record.level(),
                record.wordSetId(),
                record.wordSetName(),
                record.collectionId(),
                record.collectionName(),
                record.pronunciationUs(),
                record.pronunciationUk(),
                record.audioUsUrl(),
                record.audioUkUrl(),
                record.exampleTranslation(),
                record.exampleAudioUrl(),
                record.definitionEn(),
                includeAnswerKeys ? record.acceptedAnswers() : null,
                includeAnswerKeys ? record.clozeSpans() : null,
                record.contentVersion(),
                record.createdAt(),
                record.updatedAt());
    }

    private CategoryResponse toCategory(CategoryRecord record) {
        return new CategoryResponse(
                record.id(), record.name(), record.slug(), record.description(), record.createdAt(), record.updatedAt());
    }

    private static String blank(String value) {
        return StringUtils.hasText(value) ? value.trim() : null;
    }
}
