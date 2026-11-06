package com.example.tnenglish.vocabularyservice.catalog.api;

import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;

import java.time.Instant;
import java.util.List;

public final class CatalogResponses {
    private CatalogResponses() {
    }

    public record CategoryResponse(
            Long id,
            String name,
            String slug,
            String description,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record CollectionCardResponse(
            Long id,
            String name,
            String slug,
            String description,
            String thumbnailUrl,
            String level,
            String plan,
            List<CategoryResponse> categories,
            Integer displayOrder,
            Boolean isPublished,
            long wordSetCount,
            long totalWords,
            String groupingMode,
            Integer contentVersion,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record WordSetResponse(
            Long id,
            String name,
            String description,
            Long vocabularySetId,
            String vocabularySetName,
            Integer displayOrder,
            long wordCount,
            String groupKey,
            String groupLabel,
            Integer groupSortOrder,
            String cefrLevel,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record WordResponse(
            Long id,
            String word,
            String meaning,
            String pronunciation,
            String exampleSentence,
            String audioUrl,
            String imageUrl,
            String partOfSpeech,
            String level,
            Long wordSetId,
            String wordSetName,
            Long vocabularySetId,
            String vocabularySetName,
            String pronunciationUs,
            String pronunciationUk,
            String audioUsUrl,
            String audioUkUrl,
            String exampleTranslation,
            String exampleAudioUrl,
            String definitionEn,
            String acceptedAnswers,
            String clozeSpans,
            Integer contentVersion,
            Instant createdAt,
            Instant updatedAt) {
    }

    public record OverviewResponse(
            long collectionsTotal,
            long collectionsPublished,
            long wordSetsTotal,
            long wordsTotal,
            long progressLearnedTotal,
            long progressMasteredTotal,
            long categoriesTotal,
            Instant asOf,
            String availability) {
    }

    public record MediaMetadataResponse(String assetId, String contentType, long byteSize) {
    }

    public record PageResponse<T>(
            List<T> items,
            int page,
            int size,
            long totalElements,
            int totalPages,
            boolean hasNext,
            boolean hasPrevious) {
        public static <T> PageResponse<T> of(List<T> items, PageBounds bounds, long totalElements) {
            int totalPages = (int) Math.ceil(totalElements / (double) bounds.size());
            return new PageResponse<>(
                    items,
                    bounds.page(),
                    bounds.size(),
                    totalElements,
                    totalPages,
                    (long) (bounds.page() + 1) * bounds.size() < totalElements,
                    bounds.page() > 0 && totalElements > 0);
        }
    }
}
