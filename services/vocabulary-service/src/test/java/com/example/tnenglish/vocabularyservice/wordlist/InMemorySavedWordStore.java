package com.example.tnenglish.vocabularyservice.wordlist;

import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;

import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

public class InMemorySavedWordStore implements SavedWordStore {
    private final Map<Long, SavedWord> rows = new ConcurrentHashMap<>();
    private final Map<String, CatalogHint> catalog = new ConcurrentHashMap<>();
    private final AtomicLong ids = new AtomicLong();

    public void clear() {
        rows.clear();
        catalog.clear();
    }

    public void putCatalog(String normalized, CatalogHint hint) {
        catalog.put(normalized, hint);
    }

    @Override
    public PageSlice search(String userId, String keyword, Boolean mastered, String source, boolean alphabetical,
                            PageBounds bounds) {
        String kw = keyword == null ? null : keyword.toLowerCase(Locale.ROOT);
        Comparator<SavedWord> order = alphabetical
                ? Comparator.comparing(SavedWord::wordNormalized)
                : Comparator.comparing(SavedWord::createdAt).thenComparing(SavedWord::id).reversed();
        List<SavedWord> all = rows.values().stream()
                .filter(w -> w.userId().equals(userId))
                .filter(w -> mastered == null || w.mastered() == mastered)
                .filter(w -> source == null || source.equals(w.source()))
                .filter(w -> kw == null || contains(w.word(), kw) || contains(w.meaning(), kw) || contains(w.note(), kw))
                .sorted(order)
                .toList();
        List<SavedWord> page = all.stream()
                .skip((long) bounds.page() * bounds.size())
                .limit(bounds.size())
                .toList();
        return new PageSlice(page, all.size());
    }

    @Override
    public Optional<SavedWord> find(String userId, long id) {
        return Optional.ofNullable(rows.get(id)).filter(w -> w.userId().equals(userId));
    }

    @Override
    public Optional<SavedWord> findByNormalized(String userId, String wordNormalized) {
        return rows.values().stream()
                .filter(w -> w.userId().equals(userId) && w.wordNormalized().equals(wordNormalized))
                .findFirst();
    }

    @Override
    public SavedWord save(SavedWord word) {
        SavedWord stored = word.id() == null ? word.withId(ids.incrementAndGet()) : word;
        rows.put(stored.id(), stored);
        return stored;
    }

    @Override
    public boolean delete(String userId, long id) {
        return find(userId, id).map(w -> rows.remove(id) != null).orElse(false);
    }

    @Override
    public long count(String userId, Boolean mastered) {
        return rows.values().stream()
                .filter(w -> w.userId().equals(userId))
                .filter(w -> mastered == null || w.mastered() == mastered)
                .count();
    }

    @Override
    public List<SavedWord> practiceCandidates(String userId, int limit) {
        return rows.values().stream()
                .filter(w -> w.userId().equals(userId) && !w.mastered())
                .sorted(Comparator.comparing((SavedWord w) -> w.lastReviewedAt() == null ? 0 : 1)
                        .thenComparing(w -> w.lastReviewedAt() == null ? w.createdAt() : w.lastReviewedAt()))
                .limit(limit)
                .toList();
    }

    @Override
    public Optional<CatalogHint> lookupCatalog(String wordNormalized) {
        return Optional.ofNullable(catalog.get(wordNormalized));
    }

    private static boolean contains(String value, String kw) {
        return value != null && value.toLowerCase(Locale.ROOT).contains(kw);
    }
}
