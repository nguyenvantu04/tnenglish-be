package com.example.tnenglish.vocabularyservice.wordlist.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;
import jakarta.persistence.EntityManager;
import org.springframework.context.annotation.Profile;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

@Component
@Profile("!test")
@Transactional
public class JpaSavedWordStore implements SavedWordStore {

    private final SavedWordJpaRepository repository;
    private final EntityManager entityManager;

    public JpaSavedWordStore(SavedWordJpaRepository repository, EntityManager entityManager) {
        this.repository = repository;
        this.entityManager = entityManager;
    }

    @Override
    @Transactional(readOnly = true)
    public PageSlice search(String userId, String keyword, Boolean mastered, String source, boolean alphabetical,
                            PageBounds bounds) {
        Sort sort = alphabetical
                ? Sort.by("wordNormalized").ascending()
                : Sort.by("createdAt").descending().and(Sort.by("id").descending());
        Page<SavedWordEntity> page = repository.search(userId, keyword, mastered, source,
                PageRequest.of(bounds.page(), bounds.size(), sort));
        return new PageSlice(page.getContent().stream().map(SavedWordEntity::toDomain).toList(),
                page.getTotalElements());
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<SavedWord> find(String userId, long id) {
        return repository.findByIdAndUserId(id, userId).map(SavedWordEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<SavedWord> findByNormalized(String userId, String wordNormalized) {
        return repository.findByUserIdAndWordNormalized(userId, wordNormalized).map(SavedWordEntity::toDomain);
    }

    @Override
    public SavedWord save(SavedWord word) {
        SavedWordEntity entity;
        if (word.id() == null) {
            entity = SavedWordEntity.from(word);
        } else {
            entity = repository.findByIdAndUserId(word.id(), word.userId())
                    .orElseGet(() -> SavedWordEntity.from(word));
            entity.apply(word);
        }
        return repository.saveAndFlush(entity).toDomain();
    }

    @Override
    public boolean delete(String userId, long id) {
        return repository.deleteOwned(userId, id) > 0;
    }

    @Override
    @Transactional(readOnly = true)
    public long count(String userId, Boolean mastered) {
        return mastered == null
                ? repository.countByUserId(userId)
                : repository.countByUserIdAndMastered(userId, mastered);
    }

    @Override
    @Transactional(readOnly = true)
    public List<SavedWord> practiceCandidates(String userId, int limit) {
        return repository.practiceCandidates(userId, PageRequest.of(0, limit)).stream()
                .map(SavedWordEntity::toDomain)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<SavedWord> allPracticeCandidates(String userId, int limit) {
        return repository.allPracticeCandidates(userId, PageRequest.of(0, limit)).stream()
                .map(SavedWordEntity::toDomain)
                .toList();
    }

    /** Tra từ điển chung: chỉ bộ FREE đã publish, không đi vòng entitlement của nội dung Premium. */
    @Override
    @Transactional(readOnly = true)
    public Optional<CatalogHint> lookupCatalog(String wordNormalized) {
        return lookupCatalogEntry(wordNormalized)
                .map(e -> new CatalogHint(e.vocabularyId(), e.meaning(), e.pronunciation(), e.partOfSpeech(),
                        e.audioUrl(), e.imageUrl(), e.exampleSentence()));
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<DictionaryEntry> lookupCatalogEntry(String wordNormalized) {
        if (wordNormalized == null || wordNormalized.isBlank()) {
            return Optional.empty();
        }
        String exact = wordNormalized.trim().toLowerCase(Locale.ROOT);
        Set<String> candidates = lemmaCandidates(exact);
        List<Object[]> rows = entityManager.createQuery("""
                        select w.id, w.word, w.meaning, w.pronunciation, w.pronunciationUs, w.pronunciationUk,
                               w.partOfSpeech, coalesce(ws.cefrLevel, c.level, w.level), w.definitionEn,
                               w.exampleSentence, w.exampleTranslation, w.audioUrl, w.audioUsUrl, w.audioUkUrl,
                               w.imageUrl, c.name, ws.name
                        from WordEntity w
                        join w.wordSet ws
                        join ws.collection c
                        where lower(w.word) in :candidates and c.published = true and c.accessLevel = 'FREE'
                        order by case when lower(w.word) = :exact then 0 else 1 end, w.id asc
                        """, Object[].class)
                .setParameter("candidates", candidates)
                .setParameter("exact", exact)
                .setMaxResults(1)
                .getResultList();
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        return Optional.of(toDictionaryEntry(rows.get(0)));
    }

    @Override
    @Transactional(readOnly = true)
    public List<DictionaryEntry> searchCatalog(String query, int limit) {
        int safeLimit = Math.max(1, Math.min(limit, 30));
        int fetchLimit = Math.min(safeLimit * 3, 90);
        String trimmed = query == null ? "" : query.trim().toLowerCase(Locale.ROOT);
        List<Object[]> rows;
        if (trimmed.isEmpty()) {
            rows = entityManager.createQuery("""
                            select w.id, w.word, w.meaning, w.pronunciation, w.pronunciationUs, w.pronunciationUk,
                                   w.partOfSpeech, coalesce(ws.cefrLevel, c.level, w.level), w.definitionEn,
                                   w.exampleSentence, w.exampleTranslation, w.audioUrl, w.audioUsUrl, w.audioUkUrl,
                                   w.imageUrl, c.name, ws.name
                            from WordEntity w
                            join w.wordSet ws
                            join ws.collection c
                            where c.published = true and c.accessLevel = 'FREE'
                            order by w.id asc
                            """, Object[].class)
                    .setMaxResults(fetchLimit)
                    .getResultList();
        } else {
            String escaped = escapeLike(trimmed);
            String prefix = escaped + "%";
            String contains = "%" + escaped + "%";
            rows = entityManager.createQuery("""
                            select w.id, w.word, w.meaning, w.pronunciation, w.pronunciationUs, w.pronunciationUk,
                                   w.partOfSpeech, coalesce(ws.cefrLevel, c.level, w.level), w.definitionEn,
                                   w.exampleSentence, w.exampleTranslation, w.audioUrl, w.audioUsUrl, w.audioUkUrl,
                                   w.imageUrl, c.name, ws.name
                            from WordEntity w
                            join w.wordSet ws
                            join ws.collection c
                            where c.published = true and c.accessLevel = 'FREE'
                              and (lower(w.word) like :contains escape '!'
                                or lower(w.meaning) like :contains escape '!')
                            order by case
                                when lower(w.word) = :exact then 0
                                when lower(w.word) like :prefix escape '!' then 1
                                when lower(w.word) like :contains escape '!' then 2
                                else 3
                            end, w.id asc
                            """, Object[].class)
                    .setParameter("exact", trimmed)
                    .setParameter("prefix", prefix)
                    .setParameter("contains", contains)
                    .setMaxResults(fetchLimit)
                    .getResultList();
        }
        Map<String, DictionaryEntry> unique = new LinkedHashMap<>();
        for (Object[] row : rows) {
            DictionaryEntry entry = toDictionaryEntry(row);
            String key = (entry.word() == null ? "" : entry.word().toLowerCase(Locale.ROOT))
                    + "|" + (entry.partOfSpeech() == null ? "" : entry.partOfSpeech().toLowerCase(Locale.ROOT));
            unique.putIfAbsent(key, entry);
            if (unique.size() >= safeLimit) {
                break;
            }
        }
        return new ArrayList<>(unique.values());
    }

    private static DictionaryEntry toDictionaryEntry(Object[] row) {
        String pronunciation = firstNonBlank((String) row[3], (String) row[4], (String) row[5]);
        String audioUrl = firstNonBlank((String) row[11], (String) row[12], (String) row[13]);
        return new DictionaryEntry(
                (Long) row[0],
                (String) row[1],
                (String) row[2],
                pronunciation,
                (String) row[4],
                (String) row[5],
                (String) row[6],
                (String) row[7],
                (String) row[8],
                (String) row[9],
                (String) row[10],
                audioUrl,
                (String) row[12],
                (String) row[13],
                (String) row[14],
                (String) row[15],
                (String) row[16]);
    }

    private static String firstNonBlank(String... values) {
        for (String value : values) {
            if (value != null && !value.isBlank()) {
                return value;
            }
        }
        return null;
    }

    private static String escapeLike(String raw) {
        // Escape tường minh, kể cả '[' của SQL Server; không ghép dữ liệu vào JPQL.
        return raw.replace("!", "!!").replace("%", "!%").replace("_", "!_").replace("[", "![");
    }

    /** Sinh các dạng gốc phổ biến để tra được từ chia động từ/số nhiều trong catalog. */
    private static Set<String> lemmaCandidates(String word) {
        Set<String> set = new LinkedHashSet<>();
        set.add(word);
        if (word.length() <= 3 || word.contains(" ")) {
            return set;
        }
        if (word.endsWith("ies") && word.length() > 4) {
            set.add(word.substring(0, word.length() - 3) + "y");
        }
        if (word.endsWith("ied") && word.length() > 4) {
            set.add(word.substring(0, word.length() - 3) + "y");
        }
        if (word.endsWith("es") && word.length() > 4) {
            set.add(word.substring(0, word.length() - 2));
            set.add(word.substring(0, word.length() - 1));
        } else if (word.endsWith("s") && !word.endsWith("ss") && word.length() > 3) {
            set.add(word.substring(0, word.length() - 1));
        }
        if (word.endsWith("ed") && word.length() > 4) {
            String stem = word.substring(0, word.length() - 2);
            set.add(stem);
            set.add(stem + "e");
            if (stem.length() > 2 && stem.charAt(stem.length() - 1) == stem.charAt(stem.length() - 2)) {
                set.add(stem.substring(0, stem.length() - 1));
            }
        }
        if (word.endsWith("ing") && word.length() > 5) {
            String stem = word.substring(0, word.length() - 3);
            set.add(stem);
            set.add(stem + "e");
            if (stem.length() > 2 && stem.charAt(stem.length() - 1) == stem.charAt(stem.length() - 2)) {
                set.add(stem.substring(0, stem.length() - 1));
            }
        }
        return set;
    }
}
