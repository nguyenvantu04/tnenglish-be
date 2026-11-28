package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.catalog.application.CatalogReadException;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CategoryRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionFilter;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.MediaAsset;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.OverviewCounts;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.PageSlice;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordFilter;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordSetRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogStore;
import org.springframework.context.annotation.Profile;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

@Component
@Profile("!test")
@Transactional(readOnly = true)
public class JpaCatalogStore implements CatalogStore {
    private final CollectionJpaRepository collections;
    private final WordSetJpaRepository wordSets;
    private final WordJpaRepository words;
    private final CategoryJpaRepository categories;
    private final ProgressJpaRepository progress;
    private final MediaJpaRepository media;

    public JpaCatalogStore(
            CollectionJpaRepository collections,
            WordSetJpaRepository wordSets,
            WordJpaRepository words,
            CategoryJpaRepository categories,
            ProgressJpaRepository progress,
            MediaJpaRepository media) {
        this.collections = collections;
        this.wordSets = wordSets;
        this.words = words;
        this.categories = categories;
        this.progress = progress;
        this.media = media;
    }

    @Override
    public PageSlice<CollectionRecord> collections(CollectionFilter filter, int page, int size) {
        try {
            Page<VocabularyCollectionEntity> result = collections.search(
                    filter.keyword(),
                    filter.categoryId(),
                    filter.categorySlug(),
                    filter.publishedOnly(),
                    filter.topicId(),
                    filter.level(),
                    filter.goal(),
                    PageRequest.of(page, size, Sort.by("displayOrder").ascending().and(Sort.by("id"))));
            List<Long> ids = result.getContent().stream().map(VocabularyCollectionEntity::getId).toList();
            Map<Long, VocabularyCollectionEntity> withCategories = loadCollections(ids);
            Map<Long, Long> wordSetCounts = counts(emptySafe(ids, wordSets::countByCollectionIds));
            Map<Long, Long> wordCounts = counts(emptySafe(ids, words::countByCollectionIds));
            return new PageSlice<>(
                    ids.stream()
                            .map(id -> toCollection(withCategories.getOrDefault(id, findStub(result, id)), wordSetCounts, wordCounts))
                            .toList(),
                    result.getTotalElements());
        } catch (RuntimeException ex) {
            throw new CatalogReadException("Không đọc được catalog", ex);
        }
    }

    @Override
    public Optional<CollectionRecord> collection(long id) {
        return collections.findById(id).map(entity -> toCollection(entity, singleCount(wordSets, id), singleWordCount(id)));
    }

    @Override
    public Optional<CollectionRecord> collectionBySlug(String slug) {
        return collections.findBySlug(slug).map(entity -> {
            long id = entity.getId();
            return toCollection(entity, singleCount(wordSets, id), singleWordCount(id));
        });
    }

    @Override
    public Optional<WordSetRecord> wordSet(long id) {
        return wordSets.findById(id).map(entity -> toWordSet(entity, words.countByWordSetId(entity.getId())));
    }

    @Override
    public PageSlice<WordSetRecord> wordSets(long collectionId, int page, int size) {
        Page<WordSetEntity> result = wordSets.findByCollectionId(
                collectionId, PageRequest.of(page, size, Sort.by("displayOrder").ascending().and(Sort.by("id"))));
        List<Long> ids = result.getContent().stream().map(WordSetEntity::getId).toList();
        Map<Long, Long> wordCounts = counts(emptySafe(ids, words::countByWordSetIds));
        return new PageSlice<>(
                result.getContent().stream()
                        .map(entity -> toWordSet(entity, wordCounts.getOrDefault(entity.getId(), 0L)))
                        .toList(),
                result.getTotalElements());
    }

    @Override
    public PageSlice<WordSetRecord> wordSets(long collectionId, int page, int size, String level) {
        if (level == null) return wordSets(collectionId, page, size);
        Page<WordSetEntity> result = wordSets.findAtLevel(collectionId, level,
                PageRequest.of(page, size, Sort.by("displayOrder").ascending().and(Sort.by("id"))));
        Map<Long, Long> counts = counts(emptySafe(result.getContent().stream().map(WordSetEntity::getId).toList(), words::countByWordSetIds));
        return new PageSlice<>(result.getContent().stream().map(s -> toWordSet(s, counts.getOrDefault(s.getId(), 0L))).toList(), result.getTotalElements());
    }

    @Override
    public Optional<WordRecord> word(long id) {
        return words.findById(id).map(this::toWord);
    }

    @Override
    public PageSlice<WordRecord> words(WordFilter filter, int page, int size) {
        Page<WordEntity> result = words.search(
                filter.wordSetId(),
                filter.collectionId(),
                filter.keyword(),
                filter.publishedOnly(),
                filter.excludePremium(),
                PageRequest.of(page, size, Sort.by("id")));
        return new PageSlice<>(result.getContent().stream().map(this::toWord).toList(), result.getTotalElements());
    }

    @Override
    public boolean anyPremiumMatch(String keyword) {
        return keyword != null && words.countPremiumMatches(keyword) > 0;
    }

    @Override
    public PageSlice<CategoryRecord> categories(String keyword, int page, int size) {
        Page<VocabularyCategoryEntity> result = categories.search(
                keyword, PageRequest.of(page, size, Sort.by("name").ascending()));
        return new PageSlice<>(result.getContent().stream().map(this::toCategory).toList(), result.getTotalElements());
    }

    @Override
    public Optional<CategoryRecord> category(long id) {
        return categories.findById(id).map(this::toCategory);
    }

    @Override
    public OverviewCounts overview() {
        try {
            return new OverviewCounts(
                    collections.count(),
                    collections.countByPublishedTrue(),
                    wordSets.count(),
                    words.count(),
                    progress.countByStatusNot("NEW"),
                    progress.countByStatus("MASTERED"),
                    categories.count());
        } catch (RuntimeException ex) {
            throw new CatalogReadException("Không đọc được thống kê vocabulary", ex);
        }
    }

    @Override
    public Optional<MediaAsset> media(String assetId) {
        return media.findById(assetId).map(entity ->
                new MediaAsset(entity.getAssetId(), entity.getStorageKey(), entity.getContentType(), entity.getByteSize()));
    }

    private Map<Long, Long> singleCount(WordSetJpaRepository repository, long collectionId) {
        return counts(repository.countByCollectionIds(List.of(collectionId)));
    }

    private Map<Long, Long> singleWordCount(long collectionId) {
        return counts(words.countByCollectionIds(List.of(collectionId)));
    }

    private Map<Long, VocabularyCollectionEntity> loadCollections(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        Map<Long, VocabularyCollectionEntity> loaded = new HashMap<>();
        for (VocabularyCollectionEntity entity : collections.findWithCategoriesByIdIn(ids)) {
            loaded.put(entity.getId(), entity);
        }
        return loaded;
    }

    private static VocabularyCollectionEntity findStub(Page<VocabularyCollectionEntity> page, long id) {
        return page.getContent().stream()
                .filter(entity -> entity.getId() == id)
                .findFirst()
                .orElseThrow();
    }

    private List<Object[]> emptySafe(List<Long> ids, java.util.function.Function<List<Long>, List<Object[]>> query) {
        return ids.isEmpty() ? List.of() : query.apply(ids);
    }

    private Map<Long, Long> counts(List<Object[]> rows) {
        Map<Long, Long> values = new HashMap<>();
        for (Object[] row : rows) {
            values.put(((Number) row[0]).longValue(), ((Number) row[1]).longValue());
        }
        return values;
    }

    private CollectionRecord toCollection(
            VocabularyCollectionEntity entity, Map<Long, Long> wordSetCounts, Map<Long, Long> wordCounts) {
        return new CollectionRecord(
                entity.getId(),
                entity.getName(),
                entity.getSlug(),
                entity.getDescription(),
                entity.getThumbnailUrl(),
                entity.getLevel(),
                entity.getAccessLevel(),
                entity.isPublished(),
                entity.getDisplayOrder() == null ? 0 : entity.getDisplayOrder(),
                entity.getGroupingMode(),
                entity.getContentVersion(),
                entity.getCategories().stream().map(this::toCategory).toList(),
                wordSetCounts.getOrDefault(entity.getId(), 0L),
                wordCounts.getOrDefault(entity.getId(), 0L),
                entity.getCreatedAt(),
                entity.getUpdatedAt());
    }

    private WordSetRecord toWordSet(WordSetEntity entity, long wordCount) {
        VocabularyCollectionEntity collection = entity.getCollection();
        return new WordSetRecord(
                entity.getId(),
                entity.getName(),
                entity.getDescription(),
                collection.getId(),
                collection.getName(),
                collection.isPublished(),
                collection.getAccessLevel(),
                entity.getDisplayOrder(),
                entity.getGroupKey(),
                entity.getGroupLabel(),
                entity.getGroupSortOrder(),
                entity.getCefrLevel(),
                wordCount,
                entity.getCreatedAt(),
                entity.getUpdatedAt());
    }

    private WordRecord toWord(WordEntity entity) {
        WordSetEntity wordSet = entity.getWordSet();
        VocabularyCollectionEntity collection = wordSet.getCollection();
        return new WordRecord(
                entity.getId(),
                entity.getWord(),
                entity.getMeaning(),
                entity.getPronunciation(),
                entity.getExampleSentence(),
                entity.getAudioUrl(),
                entity.getImageUrl(),
                entity.getPartOfSpeech(),
                entity.getLevel(),
                wordSet.getId(),
                wordSet.getName(),
                collection.getId(),
                collection.getName(),
                collection.isPublished(),
                collection.getAccessLevel(),
                entity.getPronunciationUs(),
                entity.getPronunciationUk(),
                entity.getAudioUsUrl(),
                entity.getAudioUkUrl(),
                entity.getExampleTranslation(),
                entity.getExampleAudioUrl(),
                entity.getDefinitionEn(),
                entity.getAcceptedAnswers(),
                entity.getClozeSpans(),
                entity.getContentVersion(),
                entity.getCreatedAt(),
                entity.getUpdatedAt());
    }

    private CategoryRecord toCategory(VocabularyCategoryEntity entity) {
        return new CategoryRecord(
                entity.getId(),
                entity.getName(),
                entity.getSlug(),
                entity.getDescription(),
                entity.getCreatedAt(),
                entity.getUpdatedAt());
    }
}
