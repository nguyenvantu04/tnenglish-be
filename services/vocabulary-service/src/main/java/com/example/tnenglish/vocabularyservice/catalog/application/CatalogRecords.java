package com.example.tnenglish.vocabularyservice.catalog.application;

import java.time.Instant;
import java.util.List;

/** Record catalog dùng chung giữa store in-memory (test) và JPA. Không phải entity api. */
public final class CatalogRecords {
    private CatalogRecords() {
    }

    public record CategoryRecord(
            long id,
            String name,
            String slug,
            String description,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record CollectionRecord(
            long id,
            String name,
            String slug,
            String description,
            String thumbnailUrl,
            String level,
            String plan,
            boolean published,
            int displayOrder,
            String groupingMode,
            int contentVersion,
            List<CategoryRecord> categories,
            long wordSetCount,
            long wordCount,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record WordSetRecord(
            long id,
            String name,
            String description,
            long collectionId,
            String collectionName,
            boolean collectionPublished,
            String collectionPlan,
            int displayOrder,
            String groupKey,
            String groupLabel,
            Integer groupSortOrder,
            String cefrLevel,
            long wordCount,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record WordRecord(
            long id,
            String word,
            String meaning,
            String pronunciation,
            String exampleSentence,
            String audioUrl,
            String imageUrl,
            String partOfSpeech,
            String level,
            long wordSetId,
            String wordSetName,
            long collectionId,
            String collectionName,
            boolean collectionPublished,
            String collectionPlan,
            String pronunciationUs,
            String pronunciationUk,
            String audioUsUrl,
            String audioUkUrl,
            String exampleTranslation,
            String exampleAudioUrl,
            String definitionEn,
            String acceptedAnswers,
            String clozeSpans,
            int contentVersion,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record MediaAsset(String assetId, String storageKey, String contentType, long byteSize) {
    }

    public record OverviewCounts(
            long collectionsTotal,
            long collectionsPublished,
            long wordSetsTotal,
            long wordsTotal,
            long progressLearnedTotal,
            long progressMasteredTotal,
            long categoriesTotal) {
    }

    public record PageSlice<T>(List<T> items, long totalElements) {
    }

    public record CollectionFilter(String keyword, Long categoryId, String categorySlug, boolean publishedOnly, Long topicId, String level, String goal) {
        public CollectionFilter(String keyword, Long categoryId, String categorySlug, boolean publishedOnly, Long topicId, String level) {
            this(keyword, categoryId, categorySlug, publishedOnly, topicId, level, null);
        }
        public CollectionFilter(String keyword, Long categoryId, String categorySlug, boolean publishedOnly) {
            this(keyword, categoryId, categorySlug, publishedOnly, null, null);
        }
        public CollectionFilter(String keyword, Long categoryId, String categorySlug, boolean publishedOnly, Long topicId) {
            this(keyword, categoryId, categorySlug, publishedOnly, topicId, null);
        }
    }

    public record WordFilter(
            Long wordSetId,
            Long collectionId,
            String keyword,
            boolean publishedOnly,
            boolean excludePremium) {
    }
}
