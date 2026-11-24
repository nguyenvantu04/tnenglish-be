package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionFilter;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.CollectionRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.MediaAsset;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.OverviewCounts;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.PageSlice;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordFilter;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordRecord;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.WordSetRecord;

import java.util.Optional;

public interface CatalogStore {
    PageSlice<CollectionRecord> collections(CollectionFilter filter, int page, int size);

    Optional<CollectionRecord> collection(long id);

    Optional<CollectionRecord> collectionBySlug(String slug);

    Optional<WordSetRecord> wordSet(long id);

    PageSlice<WordSetRecord> wordSets(long collectionId, int page, int size);

    default PageSlice<WordSetRecord> wordSets(long collectionId, int page, int size, String level) {
        if (level == null) return wordSets(collectionId, page, size);
        throw new UnsupportedOperationException("Level-filtered units not implemented by this store");
    }

    Optional<WordRecord> word(long id);

    PageSlice<WordRecord> words(WordFilter filter, int page, int size);

    boolean anyPremiumMatch(String keyword);

    PageSlice<CatalogRecords.CategoryRecord> categories(String keyword, int page, int size);

    Optional<CatalogRecords.CategoryRecord> category(long id);

    OverviewCounts overview();

    Optional<MediaAsset> media(String assetId);
}
