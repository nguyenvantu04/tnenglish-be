package com.example.tnenglish.vocabularyservice.catalog;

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

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Optional;

public class InMemoryCatalogStore implements CatalogStore {
    private final List<CollectionRecord> collections = new ArrayList<>();
    private final List<WordSetRecord> wordSets = new ArrayList<>();
    private final List<WordRecord> words = new ArrayList<>();
    private final List<CategoryRecord> categories = new ArrayList<>();
    private final List<MediaAsset> media = new ArrayList<>();
    private final java.util.Map<Long, java.util.Set<Long>> collectionTopics = new java.util.HashMap<>();
    private long learned;
    private long mastered;
    private boolean failOverview;

    public void clear() {
        collections.clear();
        collectionTopics.clear();
        wordSets.clear();
        words.clear();
        categories.clear();
        media.clear();
        learned = 0;
        mastered = 0;
        failOverview = false;
    }

    public void addCollection(CollectionRecord record) { collections.add(record); }
    public void addTopicLink(long collectionId, long topicId) {
        collectionTopics.computeIfAbsent(collectionId, id -> new java.util.HashSet<>()).add(topicId);
    }
    public void addWordSet(WordSetRecord record) { wordSets.add(record); }
    public void addWord(WordRecord record) { words.add(record); }
    public void addCategory(CategoryRecord record) { categories.add(record); }
    public void addMedia(MediaAsset asset) { media.add(asset); }
    public void setProgress(long learned, long mastered) {
        this.learned = learned;
        this.mastered = mastered;
    }
    public void setFailOverview(boolean failOverview) { this.failOverview = failOverview; }

    @Override
    public PageSlice<CollectionRecord> collections(CollectionFilter filter, int page, int size) {
        List<CollectionRecord> matched = collections.stream()
                .filter(item -> !filter.publishedOnly() || item.published())
                .filter(item -> filter.keyword() == null || contains(item.name(), filter.keyword()))
                .filter(item -> filter.level() == null || filter.level().equalsIgnoreCase(item.level()))
                .filter(item -> filter.topicId() == null || collectionTopics.getOrDefault(item.id(), java.util.Set.of()).contains(filter.topicId()))
                .filter(item -> filter.categoryId() == null || item.categories().stream()
                        .anyMatch(category -> category.id() == filter.categoryId()))
                .filter(item -> filter.categorySlug() == null || item.categories().stream()
                        .anyMatch(category -> filter.categorySlug().equals(category.slug())))
                .sorted(Comparator.comparingInt(CollectionRecord::displayOrder).thenComparingLong(CollectionRecord::id))
                .toList();
        return page(matched, page, size);
    }

    @Override
    public Optional<CollectionRecord> collection(long id) {
        return collections.stream().filter(item -> item.id() == id).findFirst();
    }

    @Override
    public Optional<CollectionRecord> collectionBySlug(String slug) {
        return collections.stream().filter(item -> slug.equals(item.slug())).findFirst();
    }

    @Override
    public Optional<WordSetRecord> wordSet(long id) {
        return wordSets.stream().filter(item -> item.id() == id).findFirst();
    }

    @Override
    public PageSlice<WordSetRecord> wordSets(long collectionId, int page, int size) {
        List<WordSetRecord> matched = wordSets.stream()
                .filter(item -> item.collectionId() == collectionId)
                .sorted(Comparator.comparingInt(WordSetRecord::displayOrder).thenComparingLong(WordSetRecord::id))
                .toList();
        return page(matched, page, size);
    }

    @Override
    public Optional<WordRecord> word(long id) {
        return words.stream().filter(item -> item.id() == id).findFirst();
    }

    @Override
    public PageSlice<WordRecord> words(WordFilter filter, int page, int size) {
        List<WordRecord> matched = words.stream()
                .filter(item -> !filter.publishedOnly() || item.collectionPublished())
                .filter(item -> filter.wordSetId() == null || item.wordSetId() == filter.wordSetId())
                .filter(item -> filter.collectionId() == null || item.collectionId() == filter.collectionId())
                .filter(item -> filter.keyword() == null
                        || contains(item.word(), filter.keyword())
                        || contains(item.meaning(), filter.keyword()))
                .filter(item -> !filter.excludePremium() || !"PREMIUM".equals(item.collectionPlan()))
                .sorted(Comparator.comparingLong(WordRecord::id))
                .toList();
        return page(matched, page, size);
    }

    @Override
    public boolean anyPremiumMatch(String keyword) {
        return words.stream().anyMatch(item -> item.collectionPublished()
                && "PREMIUM".equals(item.collectionPlan())
                && (contains(item.word(), keyword) || contains(item.meaning(), keyword)));
    }

    @Override
    public PageSlice<CategoryRecord> categories(String keyword, int page, int size) {
        List<CategoryRecord> matched = categories.stream()
                .filter(item -> keyword == null || contains(item.name(), keyword))
                .sorted(Comparator.comparing(CategoryRecord::name))
                .toList();
        return page(matched, page, size);
    }

    @Override
    public Optional<CategoryRecord> category(long id) {
        return categories.stream().filter(item -> item.id() == id).findFirst();
    }

    @Override
    public OverviewCounts overview() {
        if (failOverview) {
            throw new CatalogReadException("forced");
        }
        return new OverviewCounts(
                collections.size(),
                collections.stream().filter(CollectionRecord::published).count(),
                wordSets.size(),
                words.size(),
                learned,
                mastered,
                categories.size());
    }

    @Override
    public Optional<MediaAsset> media(String assetId) {
        return media.stream().filter(item -> item.assetId().equals(assetId)).findFirst();
    }

    private static boolean contains(String value, String keyword) {
        return value != null && keyword != null
                && value.toLowerCase(Locale.ROOT).contains(keyword.toLowerCase(Locale.ROOT));
    }

    private static <T> PageSlice<T> page(List<T> matched, int page, int size) {
        int from = Math.min(page * size, matched.size());
        int to = Math.min(from + size, matched.size());
        return new PageSlice<>(matched.subList(from, to), matched.size());
    }
}
