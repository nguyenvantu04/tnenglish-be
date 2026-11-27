package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.catalog.domain.AccessPlan;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordSetEntity;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource;
import com.example.tnenglish.vocabularyservice.learning.domain.EligibilityOrder;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Component
@Profile("!test")
@Transactional(readOnly = true)
public class JpaEligibleWordSource implements EligibleWordSource {
    private static final int MAX_CANDIDATES = 50;
    private static final int MAX_ID_SCAN = EligibilityOrder.MAX_ID_SCAN;

    @PersistenceContext
    private EntityManager em;

    @Override
    public List<EligibleWord> load(String source, Long sourceId, boolean excludePremium, int limit) {
        return select(new Selection(null, source, sourceId, "SRS", excludePremium, Instant.EPOCH, limit, 1L));
    }

    @Override
    public List<EligibleWord> due(String userId, Instant cutoff, boolean excludePremium, int limit) {
        return select(new Selection(userId, "DAILY_DUE", null, "SRS", excludePremium, cutoff, limit, 1L));
    }

    @Override
    public List<EligibleWord> select(Selection selection) {
        int bounded = Math.min(Math.max(selection.limit(), 1), MAX_CANDIDATES);
        if ("DAILY_DUE".equals(selection.source())) {
            return byIds(dueIds(selection, bounded));
        }
        if (!"WORD_SET".equals(selection.source()) || selection.sourceId() == null) {
            return List.of();
        }
        if ("CRAM".equals(selection.intent())) {
            return byIds(EligibilityOrder.cram(wordSetIds(selection), selection.seed(), bounded));
        }
        List<Long> due = dueIds(selection, bounded);
        int remaining = Math.max(bounded - due.size(), 0);
        List<Long> fresh = remaining == 0 ? List.of() : newIds(selection, remaining);
        List<Long> ordered = new ArrayList<>(due.size() + fresh.size());
        ordered.addAll(due);
        ordered.addAll(fresh);
        return byIds(ordered);
    }

    @Override
    public long count(Selection selection) {
        // Không cắt ở giới hạn phiên: dùng đúng bộ lọc due/new, audio và cloze của select().
        if ("DAILY_DUE".equals(selection.source())) {
            return dueIds(selection, Integer.MAX_VALUE).stream().distinct().count();
        }
        if (!"WORD_SET".equals(selection.source()) || selection.sourceId() == null) return 0;
        if ("CRAM".equals(selection.intent())) {
            var query = em.createQuery(
                    "select w.id from WordEntity w join w.wordSet ws join ws.collection c "
                            + "where ws.id = :setId and c.published = true "
                            + "and (:excludePremium = false or c.accessLevel <> 'PREMIUM') order by w.id", Long.class)
                    .setParameter("setId", selection.sourceId())
                    .setParameter("excludePremium", selection.excludePremium());
            return eligibleIds(query, selection, Integer.MAX_VALUE).stream().distinct().count();
        }
        return java.util.stream.Stream.concat(dueIds(selection, Integer.MAX_VALUE).stream(),
                newIds(selection, Integer.MAX_VALUE).stream()).distinct().count();
    }

    private List<Long> dueIds(Selection selection, int limit) {
        if (limit <= 0 || selection.userId() == null || selection.cutoff() == null) {
            return List.of();
        }
        String setFilter = "WORD_SET".equals(selection.source()) ? " and ws.id = :setId" : "";
        var query = em.createQuery(
                        "select w.id from WordEntity w join w.wordSet ws join ws.collection c, "
                                + "UserVocabularyProgressEntity p "
                                + "where p.vocabularyId = w.id and p.userId = :userId and c.published = true"
                                + setFilter
                                + " and p.status <> 'NEW' and p.nextReviewAt is not null and p.nextReviewAt < :cutoff "
                                + "and (:excludePremium = false or c.accessLevel <> 'PREMIUM') "
                                + "order by p.nextReviewAt, w.id",
                        Long.class)
                .setParameter("userId", selection.userId())
                .setParameter("cutoff", selection.cutoff())
                .setParameter("excludePremium", selection.excludePremium());
        if ("WORD_SET".equals(selection.source())) {
            query.setParameter("setId", selection.sourceId());
        }
        return eligibleIds(query, selection, limit);
    }

    private List<Long> newIds(Selection selection, int limit) {
        var query = em.createQuery(
                        "select w.id from WordEntity w join w.wordSet ws join ws.collection c "
                                + "where ws.id = :setId and c.published = true "
                                + "and (:excludePremium = false or c.accessLevel <> 'PREMIUM') "
                                + "and w.id not in ("
                                + "select p.vocabularyId from UserVocabularyProgressEntity p "
                                + "where p.userId = :userId and p.status <> 'NEW') "
                                + "order by ws.displayOrder, w.id",
                        Long.class)
                .setParameter("setId", selection.sourceId())
                .setParameter("excludePremium", selection.excludePremium())
                .setParameter("userId", selection.userId() == null ? "" : selection.userId());
        return eligibleIds(query, selection, limit);
    }

    private List<Long> wordSetIds(Selection selection) {
        var query = em.createQuery(
                        "select w.id from WordEntity w join w.wordSet ws join ws.collection c "
                                + "where ws.id = :setId and c.published = true "
                                + "and (:excludePremium = false or c.accessLevel <> 'PREMIUM') "
                                + "order by w.id",
                        Long.class)
                .setParameter("setId", selection.sourceId())
                .setParameter("excludePremium", selection.excludePremium());
        return eligibleIds(query, selection, MAX_ID_SCAN);
    }

    /** Scan ordered candidates in bounded pages; invalid rows must not consume the requested limit. */
    private List<Long> eligibleIds(jakarta.persistence.TypedQuery<Long> query, Selection selection, int limit) {
        if (!"LISTENING".equals(selection.mode()) && !"CLOZE".equals(selection.mode())) {
            return query.setMaxResults(limit).getResultList();
        }
        List<Long> eligible = new ArrayList<>();
        int offset = 0;
        final int pageSize = 100;
        while (eligible.size() < limit) {
            List<Long> ids = query.setFirstResult(offset).setMaxResults(pageSize).getResultList();
            if (ids.isEmpty()) break;
            for (EligibleWord word : byIds(ids)) {
                boolean valid = "LISTENING".equals(selection.mode())
                        ? com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.canListen(word)
                        : com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine
                                .makeClozePrompt(word.word(), word.example()) != null;
                if (valid) eligible.add(word.id());
                if (eligible.size() == limit) break;
            }
            if (ids.size() < pageSize) break;
            offset = Math.addExact(offset, ids.size());
        }
        return eligible;
    }

    private List<EligibleWord> byIds(List<Long> ids) {
        if (ids.isEmpty()) {
            return List.of();
        }
        List<WordEntity> rows = em.createQuery(
                        "select w from WordEntity w join fetch w.wordSet ws join fetch ws.collection c where w.id in :ids",
                        WordEntity.class)
                .setParameter("ids", ids)
                .getResultList();
        java.util.Map<Long, WordEntity> byId = new java.util.HashMap<>();
        for (WordEntity row : rows) {
            byId.put(row.getId(), row);
        }
        List<EligibleWord> ordered = new ArrayList<>();
        for (Long id : ids) {
            WordEntity row = byId.get(id);
            if (row != null) {
                ordered.add(toWord(row));
            }
        }
        return ordered;
    }

    @Override
    public WordAccess access(long vocabularyId) {
        List<WordEntity> rows = em.createQuery(
                        "select w from WordEntity w join fetch w.wordSet ws join fetch ws.collection c where w.id = :id",
                        WordEntity.class)
                .setParameter("id", vocabularyId)
                .setMaxResults(1)
                .getResultList();
        if (rows.isEmpty()) {
            return WordAccess.missing();
        }
        var collection = rows.get(0).getWordSet().getCollection();
        return new WordAccess(true, collection.isPublished(), "PREMIUM".equals(collection.getAccessLevel()));
    }

    @Override
    public ParentAccess parent(Long sourceId) {
        if (sourceId == null) {
            return ParentAccess.missing();
        }
        List<WordSetEntity> rows = em.createQuery(
                        "select ws from WordSetEntity ws join fetch ws.collection where ws.id = :id",
                        WordSetEntity.class)
                .setParameter("id", sourceId)
                .setMaxResults(1)
                .getResultList();
        if (rows.isEmpty() || rows.get(0).getCollection() == null) {
            return ParentAccess.missing();
        }
        var collection = rows.get(0).getCollection();
        return new ParentAccess(true, collection.isPublished(), AccessPlan.fromStored(collection.getAccessLevel()));
    }

    private EligibleWord toWord(WordEntity word) {
        var collection = word.getWordSet().getCollection();
        return new EligibleWord(
                word.getId(),
                word.getWord(),
                word.getMeaning(),
                word.getPronunciation(),
                word.getWordSet().getDisplayOrder(),
                "PREMIUM".equals(collection.getAccessLevel()),
                collection.isPublished(),
                word.getExampleSentence(),
                word.getImageUrl(),
                firstAudio(word.getAudioUrl(), word.getAudioUsUrl(), word.getAudioUkUrl()));
    }

    private static String firstAudio(String... urls) {
        for (String url : urls) {
            if (url != null && !url.isBlank()) return url.trim();
        }
        return null;
    }
}
