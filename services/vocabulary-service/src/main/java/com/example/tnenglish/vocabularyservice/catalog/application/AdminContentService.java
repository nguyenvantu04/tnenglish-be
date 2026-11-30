package com.example.tnenglish.vocabularyservice.catalog.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCollectionEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyOutboxEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.WordSetEntity;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import jakarta.persistence.PersistenceContext;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Map;
import java.util.UUID;

/** Transactional admin boundary. No raw repository writes from the HTTP layer. */
@Service
@Profile("!test")
@Transactional(readOnly = true)
public class AdminContentService {
    @PersistenceContext
    private EntityManager em;
    private final ObjectMapper mapper;
    private final boolean writesEnabled;

    public AdminContentService(ObjectMapper mapper,
            @Value("${app.vocabulary.admin-writes-enabled:${tnenglish.vocabulary.admin-writes-enabled:true}}") boolean writesEnabled) {
        this.mapper = mapper;
        this.writesEnabled = writesEnabled;
    }

    public record WordContent(long id, long collectionId, AdminContentDraft draft) {}

    public record ImportRow(AdminWordImportDraft.Row row, boolean repeatedSpelling, boolean existingSpelling) {}
    public record ImportPreview(long wordSetId, long collectionId, int collectionVersion, java.util.List<ImportRow> rows) {}
    public record ImportedWords(long wordSetId, long collectionId, int collectionVersion, java.util.List<Long> wordIds) {}

    /** Preview holds no durable ticket; commit revalidates under the same parent-first lock discipline. */
    @Transactional
    public ImportPreview previewWordImport(long id, AdminWordImportDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminWordImportDraft draft = input.validated();
        WordSetEntity set = lockImportSet(id, draft.expectedCollectionVersion());
        return importPreview(set, draft);
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public ImportedWords importWords(long id, AdminWordImportDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminWordImportDraft draft = input.validated();
        WordSetEntity set = lockImportSet(id, draft.expectedCollectionVersion());
        ImportPreview preview = importPreview(set, draft);
        if (!Boolean.TRUE.equals(draft.acknowledgeDuplicates()) && preview.rows().stream()
                .anyMatch(row -> row.repeatedSpelling() || row.existingSpelling())) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        Instant now = Instant.now();
        var ids = new java.util.ArrayList<Long>();
        for (var row : preview.rows()) {
            WordEntity word = WordEntity.createCore(set, row.row().word(), row.row().meaning(), now);
            em.persist(word); ids.add(word.getId());
            audit("VocabularyWordCreated", word.getId(), actor, 0, 1, now);
        }
        int changed = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", preview.collectionId())
                .setParameter("version", draft.expectedCollectionVersion()).executeUpdate();
        if (changed != 1) conflict();
        audit("VocabularyWordsImported", id, actor, draft.expectedCollectionVersion(), draft.expectedCollectionVersion() + 1, now);
        em.flush(); em.clear();
        return new ImportedWords(id, preview.collectionId(), requireCollection(preview.collectionId(), false).getContentVersion(),
                java.util.List.copyOf(ids));
    }

    private WordSetEntity lockImportSet(long id, int version) {
        WordSetEntity set = requireWordSet(id);
        long collectionId = set.getCollection().getId();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent); em.refresh(set, LockModeType.PESSIMISTIC_WRITE);
        if (!set.getCollection().getId().equals(collectionId) || parent.getContentVersion() != version) conflict();
        return set;
    }

    private ImportPreview importPreview(WordSetEntity set, AdminWordImportDraft draft) {
        var counts = new java.util.HashMap<String, Integer>();
        for (var row : draft.rows()) counts.merge(importSpelling(row.word()), 1, Integer::sum);
        var existing = new java.util.HashSet<String>();
        long afterId = 0;
        while (true) {
            var page = em.createQuery("""
                    select w.id, w.word from WordEntity w where w.wordSet.id=:id and w.id>:afterId order by w.id
                    """, Object[].class).setParameter("id", set.getId()).setParameter("afterId", afterId)
                    .setMaxResults(100).getResultList();
            if (page.isEmpty()) break;
            for (var row : page) {
                String spelling = importSpelling((String) row[1]);
                if (counts.containsKey(spelling)) existing.add(spelling);
                afterId = ((Number) row[0]).longValue();
            }
        }
        var rows = draft.rows().stream().map(row -> {
            String spelling = importSpelling(row.word());
            return new ImportRow(row, counts.get(spelling) > 1, existing.contains(spelling));
        }).toList();
        return new ImportPreview(set.getId(), set.getCollection().getId(), set.getCollection().getContentVersion(), rows);
    }

    /** Warning heuristic only: not a uniqueness constraint or a key for updates. */
    private static String importSpelling(String value) {
        return value == null ? "" : java.text.Normalizer.normalize(value.trim(), java.text.Normalizer.Form.NFKC)
                .toLowerCase(java.util.Locale.ROOT);
    }
    public record Publication(long id, int contentVersion, boolean published) {}
    public record WordRow(long id, String word, String meaning, long wordSetId, String wordSetName, int contentVersion) {}

    public record WordSetRow(long id, String name, String description, int displayOrder) {}

    /** Includes empty/unpublished sets without relaxing the learner catalog access policy. */
    public PageResponse<WordSetRow> wordSets(long collectionId, String keyword, Integer page, Integer size) {
        PageBounds bounds = PageBounds.parse(page, size);
        requireCollection(collectionId, false);
        int offset;
        try { offset = Math.multiplyExact(bounds.page(), bounds.size()); }
        catch (ArithmeticException ex) { throw new AppException(VocabularyErrorCode.INVALID_PAGE); }
        String search = keyword == null ? "" : keyword.trim().toLowerCase(java.util.Locale.ROOT);
        if (search.length() > 255) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        String filter = " from WordSetEntity s where s.collection.id=:id"
                + " and (:keyword='' or locate(:keyword, lower(s.name))>0 or locate(:keyword, lower(s.description))>0)";
        long count = em.createQuery("select count(s)" + filter, Long.class)
                .setParameter("id", collectionId).setParameter("keyword", search).getSingleResult();
        var rows = em.createQuery("select s" + filter + " order by s.displayOrder, s.id", WordSetEntity.class)
                .setParameter("id", collectionId).setParameter("keyword", search)
                .setFirstResult(offset).setMaxResults(bounds.size()).getResultList();
        return PageResponse.of(rows.stream().map(s -> new WordSetRow(s.getId(), s.getName(), s.getDescription(),
                s.getDisplayOrder())).toList(), bounds, count);
    }

    /** Admin-only discovery includes unpublished content; it never exposes answer metadata. */
    public PageResponse<WordRow> words(long collectionId, String keyword, Integer page, Integer size) {
        return words(collectionId, null, keyword, page, size);
    }

    /** Unit-scoped discovery uses the same admin policy, including empty/draft collections. */
    public PageResponse<WordRow> wordSetWords(long wordSetId, String keyword, Integer page, Integer size) {
        WordSetEntity set = requireWordSet(wordSetId);
        return words(set.getCollection().getId(), wordSetId, keyword, page, size);
    }

    private PageResponse<WordRow> words(long collectionId, Long wordSetId, String keyword, Integer page, Integer size) {
        PageBounds bounds = PageBounds.parse(page, size);
        requireCollection(collectionId, false);
        int offset;
        try { offset = Math.multiplyExact(bounds.page(), bounds.size()); }
        catch (ArithmeticException ex) { throw new AppException(VocabularyErrorCode.INVALID_PAGE); }
        String search = keyword == null ? "" : keyword.trim().toLowerCase(java.util.Locale.ROOT);
        if (search.length() > 255) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        String filter = " from WordEntity w join w.wordSet ws where ws.collection.id=:id"
                + " and (:wordSetId is null or ws.id=:wordSetId)"
                + " and (:keyword='' or locate(:keyword, lower(w.word))>0 or locate(:keyword, lower(w.meaning))>0)";
        long count = em.createQuery("select count(w)" + filter, Long.class)
                .setParameter("id", collectionId).setParameter("wordSetId", wordSetId).setParameter("keyword", search).getSingleResult();
        var rows = em.createQuery("select w" + filter + " order by ws.displayOrder, ws.id, w.id", WordEntity.class)
                .setParameter("id", collectionId).setParameter("wordSetId", wordSetId).setParameter("keyword", search)
                .setFirstResult(offset).setMaxResults(bounds.size()).getResultList();
        return PageResponse.of(rows.stream().map(w -> new WordRow(w.getId(), w.getWord(), w.getMeaning(),
                w.getWordSet().getId(), w.getWordSet().getName(), w.getContentVersion())).toList(), bounds, count);
    }

    public WordContent word(long id) {
        return projection(requireWord(id));
    }

    public Publication collection(long id) {
        VocabularyCollectionEntity row = requireCollection(id, false);
        return new Publication(row.getId(), row.getContentVersion(), row.isPublished());
    }

    public record CreatedCollection(long id, String slug, String accessLevel, boolean published, AdminCollectionDraft draft) {}

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public CreatedCollection createCollection(AdminCollectionCreateDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminCollectionCreateDraft draft = input.validated();
        String stem = java.text.Normalizer.normalize(draft.name(), java.text.Normalizer.Form.NFD)
                .replaceAll("\\p{M}+", "").toLowerCase(java.util.Locale.ROOT).replace('đ', 'd')
                .replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
        if (stem.isEmpty()) stem = "collection";
        if (stem.length() > 160) stem = stem.substring(0, 160).replaceAll("-$", "");
        // Random suffix is collision-resistant, not an idempotency receipt. The existing unique key remains authoritative.
        String slug = stem + "-" + UUID.randomUUID().toString().replace("-", "");
        Instant now = Instant.now();
        VocabularyCollectionEntity row = VocabularyCollectionEntity.createCore(draft.name(), slug, draft.description(),
                draft.thumbnailUrl(), draft.accessLevel(), draft.level(), now);
        em.persist(row);
        audit("VocabularyCollectionCreated", row.getId(), actor, 0, 1, now);
        em.flush();
        long id = row.getId();
        em.clear();
        VocabularyCollectionEntity saved = requireCollection(id, false);
        return new CreatedCollection(id, saved.getSlug(), saved.getAccessLevel(), saved.isPublished(), collectionContent(id).draft());
    }

    public record CollectionContent(long id, AdminCollectionDraft draft) {}

    public CollectionContent collectionContent(long id) {
        VocabularyCollectionEntity row = requireCollection(id, false);
        return new CollectionContent(id, new AdminCollectionDraft(row.getContentVersion(), row.getName(),
                row.getDescription(), row.getThumbnailUrl(), row.getLevel()));
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public CollectionContent updateCollection(long id, AdminCollectionDraft input, String actor) {
        requireWrite(actor);
        AdminCollectionDraft draft = input.validated();
        VocabularyCollectionEntity row = requireCollection(id, true);
        em.refresh(row);
        if (row.getContentVersion() != draft.expectedVersion()) conflict();
        // Preserve effective levels when switching a single-level collection to MULTI.
        if ("MULTI".equals(draft.level()) && com.example.tnenglish.common.classification.CefrLevels.inherits(row.getLevel())) {
            em.createQuery("update WordSetEntity s set s.cefrLevel=:level where s.collection.id=:id")
                    .setParameter("level", row.getLevel()).setParameter("id", id).executeUpdate();
        }
        if (row.isPublished() && "MULTI".equals(draft.level())) requireClassifiedUnits(id);
        Instant now = Instant.now();
        int changed = em.createQuery("""
                update VocabularyCollectionEntity c set c.name=:name, c.description=:description,
                c.thumbnailUrl=:thumbnail, c.level=:level, c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("name", draft.name()).setParameter("description", draft.description())
                .setParameter("thumbnail", draft.thumbnailUrl()).setParameter("level", draft.level()).setParameter("now", now)
                .setParameter("id", id).setParameter("version", draft.expectedVersion()).executeUpdate();
        if (changed != 1) conflict();
        audit("VocabularyCollectionEdited", id, actor, draft.expectedVersion(), draft.expectedVersion() + 1, now);
        em.flush();
        em.clear();
        return collectionContent(id);
    }

    public record WordSetGroup(long id, long collectionId, AdminWordSetGroupDraft draft) {}

    public WordSetGroup wordSetGroup(long id) {
        WordSetEntity row = requireWordSet(id);
        return new WordSetGroup(id, row.getCollection().getId(), new AdminWordSetGroupDraft(
                row.getCollection().getContentVersion(), row.getGroupKey(), row.getGroupLabel(), row.getGroupSortOrder()));
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public WordSetGroup updateWordSetGroup(long id, AdminWordSetGroupDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminWordSetGroupDraft draft = input.validated();
        WordSetEntity row = requireWordSet(id);
        long collectionId = row.getCollection().getId();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent);
        em.refresh(row, LockModeType.PESSIMISTIC_WRITE);
        if (parent.getContentVersion() != draft.expectedCollectionVersion()
                || !row.getCollection().getId().equals(collectionId)) conflict();
        if (draft.groupKey() != null) {
            long afterId = 0;
            while (true) {
                // Database equality also catches collation aliases; require byte-exact metadata for learner Map keys.
                var siblings = em.createQuery("""
                        select s.id, s.groupKey, s.groupLabel, s.groupSortOrder from WordSetEntity s
                        where s.collection.id=:collectionId and s.id<>:id and s.groupKey=:key and s.id>:afterId order by s.id
                        """, Object[].class).setParameter("collectionId", collectionId).setParameter("id", id)
                        .setParameter("key", draft.groupKey()).setParameter("afterId", afterId).setMaxResults(100).getResultList();
                if (siblings.isEmpty()) break;
                for (Object[] sibling : siblings) {
                    if (!draft.groupKey().equals(sibling[1]) || !draft.groupLabel().equals(sibling[2])
                            || !java.util.Objects.equals(draft.groupSortOrder(), sibling[3])) {
                        throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
                    }
                    afterId = ((Number) sibling[0]).longValue();
                }
            }
        }
        Instant now = Instant.now();
        int changed = em.createQuery("""
                update WordSetEntity s set s.groupKey=:key, s.groupLabel=:label, s.groupSortOrder=:position, s.updatedAt=:now
                where s.id=:id and s.collection.id=:collectionId
                """).setParameter("key", draft.groupKey()).setParameter("label", draft.groupLabel())
                .setParameter("position", draft.groupSortOrder()).setParameter("now", now)
                .setParameter("id", id).setParameter("collectionId", collectionId).executeUpdate();
        if (changed != 1) conflict();
        int parentChanged = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", collectionId)
                .setParameter("version", draft.expectedCollectionVersion()).executeUpdate();
        if (parentChanged != 1) conflict();
        audit("VocabularyWordSetGroupEdited", id, actor, draft.expectedCollectionVersion(),
                draft.expectedCollectionVersion() + 1, now);
        em.flush();
        em.clear();
        return wordSetGroup(id);
    }

    public record WordSetLevel(long id, long collectionId, AdminWordSetLevelDraft draft) {}

    public WordSetLevel wordSetLevel(long id) {
        WordSetEntity row = requireWordSet(id);
        return new WordSetLevel(id, row.getCollection().getId(), new AdminWordSetLevelDraft(
                row.getCollection().getContentVersion(), row.getCefrLevel()));
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public WordSetLevel updateWordSetLevel(long id, AdminWordSetLevelDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminWordSetLevelDraft draft = input.validated();
        WordSetEntity row = requireWordSet(id);
        long collectionId = row.getCollection().getId();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent);
        em.refresh(row, LockModeType.PESSIMISTIC_WRITE);
        if (parent.getContentVersion() != draft.expectedCollectionVersion()
                || !row.getCollection().getId().equals(collectionId)) conflict();
        if (!com.example.tnenglish.common.classification.CefrLevels.unitEditable(parent.getLevel())) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if (parent.isPublished() && "MULTI".equals(parent.getLevel()) && draft.cefrLevel() == null) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        Instant now = Instant.now();
        int changed = em.createQuery("""
                update WordSetEntity s set s.cefrLevel=:level, s.updatedAt=:now
                where s.id=:id and s.collection.id=:collectionId
                """).setParameter("level", draft.cefrLevel()).setParameter("now", now)
                .setParameter("id", id).setParameter("collectionId", collectionId).executeUpdate();
        if (changed != 1) conflict();
        int parentChanged = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", collectionId)
                .setParameter("version", draft.expectedCollectionVersion()).executeUpdate();
        if (parentChanged != 1) conflict();
        audit("VocabularyWordSetLevelEdited", id, actor, draft.expectedCollectionVersion(),
                draft.expectedCollectionVersion() + 1, now);
        em.flush();
        em.clear();
        return wordSetLevel(id);
    }

    public record WordSetContent(long id, long collectionId, AdminWordSetDraft draft, String collectionLevel, String effectiveLevel) {
        public WordSetContent(long id, long collectionId, AdminWordSetDraft draft) {
            this(id, collectionId, draft, "MULTI", null);
        }
    }

    public WordSetContent wordSetContent(long id) {
        WordSetEntity row = requireWordSet(id);
        return new WordSetContent(id, row.getCollection().getId(), new AdminWordSetDraft(
                row.getCollection().getContentVersion(), row.getName(), row.getDescription()),
                row.getCollection().getLevel() == null ? "UNKNOWN" : row.getCollection().getLevel(), row.getCefrLevel());
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public WordSetContent updateWordSet(long id, AdminWordSetDraft input, String actor) {
        requireWrite(actor);
        AdminWordSetDraft draft = input.validated();
        WordSetEntity row = requireWordSet(id);
        long collectionId = row.getCollection().getId();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent);
        em.refresh(row, LockModeType.PESSIMISTIC_WRITE);
        if (parent.getContentVersion() != draft.expectedCollectionVersion()) conflict();
        // Moving a word set is outside this contract; never mutate a row whose parent changed while waiting.
        if (!row.getCollection().getId().equals(collectionId)) conflict();
        Instant now = Instant.now();
        int changed = em.createQuery("""
                update WordSetEntity s set s.name=:name, s.description=:description, s.updatedAt=:now
                where s.id=:id and s.collection.id=:collectionId
                """).setParameter("name", draft.name()).setParameter("description", draft.description())
                .setParameter("now", now).setParameter("id", id).setParameter("collectionId", collectionId).executeUpdate();
        if (changed != 1) conflict();
        int parentChanged = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", collectionId)
                .setParameter("version", draft.expectedCollectionVersion()).executeUpdate();
        if (parentChanged != 1) conflict();
        audit("VocabularyWordSetEdited", id, actor, draft.expectedCollectionVersion(), draft.expectedCollectionVersion() + 1, now);
        em.flush();
        em.clear();
        return wordSetContent(id);
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public WordSetContent createWordSet(long collectionId, AdminWordSetDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminWordSetDraft draft = input.validated();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent);
        if (parent.getContentVersion() != draft.expectedCollectionVersion()) conflict();
        Integer maximum = em.createQuery("select max(s.displayOrder) from WordSetEntity s where s.collection.id=:id", Integer.class)
                .setParameter("id", collectionId).getSingleResult();
        if (maximum != null && maximum == Integer.MAX_VALUE) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        int nextOrder = Math.max(0, maximum == null ? 0 : maximum) + 1;
        Instant now = Instant.now();
        WordSetEntity set = WordSetEntity.createCore(parent, draft.name(), draft.description(), nextOrder, now);
        em.persist(set);
        int changed = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", collectionId)
                .setParameter("version", draft.expectedCollectionVersion()).executeUpdate();
        if (changed != 1) conflict();
        audit("VocabularyWordSetCreated", set.getId(), actor, draft.expectedCollectionVersion(), draft.expectedCollectionVersion() + 1, now);
        em.flush();
        long id = set.getId();
        em.clear();
        return wordSetContent(id);
    }

    /** Create all editable lesson metadata atomically; retain core creation for existing callers. */
    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public WordSetContent createWordSetWithDetails(long collectionId, AdminWordSetCreateDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminWordSetCreateDraft draft = input.validated();
        WordSetContent created = createWordSet(collectionId,
                new AdminWordSetDraft(draft.expectedCollectionVersion(), draft.name(), draft.description()), actor);
        int version = created.draft().expectedCollectionVersion();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        if (com.example.tnenglish.common.classification.CefrLevels.unitEditable(parent.getLevel()) && draft.cefrLevel() != null) {
            version = updateWordSetLevel(created.id(), new AdminWordSetLevelDraft(version, draft.cefrLevel()), actor)
                    .draft().expectedCollectionVersion();
        }
        if (draft.groupKey() != null) {
            updateWordSetGroup(created.id(), new AdminWordSetGroupDraft(version, draft.groupKey(),
                    draft.groupLabel(), draft.groupSortOrder()), actor);
        }
        parent = requireCollection(collectionId, true);
        if (parent.isPublished() && "MULTI".equals(parent.getLevel())) requireClassifiedUnits(collectionId);
        return wordSetContent(created.id());
    }

    public record MovedWordSet(long id, long collectionId, int collectionVersion, int displayOrder) {}

    /** Swap adjacent display positions only; membership, grouping and learning records are untouched. */
    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public MovedWordSet moveWordSet(long id, int expectedCollectionVersion, String direction, String actor) {
        requireWrite(actor);
        if (expectedCollectionVersion < 1 || expectedCollectionVersion == Integer.MAX_VALUE
                || !("UP".equals(direction) || "DOWN".equals(direction))) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        WordSetEntity row = requireWordSet(id);
        long collectionId = row.getCollection().getId();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent);
        em.refresh(row, LockModeType.PESSIMISTIC_WRITE);
        if (parent.getContentVersion() != expectedCollectionVersion || !row.getCollection().getId().equals(collectionId)) conflict();
        boolean up = "UP".equals(direction);
        int position = row.getDisplayOrder();
        var neighbors = em.createQuery("select s from WordSetEntity s where s.collection.id=:collectionId and s.displayOrder"
                + (up ? "<" : ">") + ":position order by s.displayOrder " + (up ? "desc" : "asc"), WordSetEntity.class)
                .setParameter("collectionId", collectionId).setParameter("position", position).setMaxResults(1)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE).getResultList();
        if (neighbors.isEmpty()) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        WordSetEntity neighbor = neighbors.getFirst();
        em.refresh(neighbor, LockModeType.PESSIMISTIC_WRITE);
        if (!neighbor.getCollection().getId().equals(collectionId)) conflict();
        int destination = neighbor.getDisplayOrder();
        // Find an unused nonnegative slot under the parent lock. Do not assume negatives are unused
        // or add one to MAX_VALUE: existing imported positions may span the full integer range.
        int temporary = 0;
        while (em.createQuery("select count(s) from WordSetEntity s where s.collection.id=:id and s.displayOrder=:position", Long.class)
                .setParameter("id", collectionId).setParameter("position", temporary).getSingleResult() != 0) {
            if (temporary == Integer.MAX_VALUE) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
            temporary++;
        }
        Instant now = Instant.now();
        // Three separately executed updates preserve UNIQUE(collection, display_order) at every step.
        setPosition(id, collectionId, position, temporary, now);
        setPosition(neighbor.getId(), collectionId, destination, position, now);
        setPosition(id, collectionId, temporary, destination, now);
        int changed = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", collectionId)
                .setParameter("version", expectedCollectionVersion).executeUpdate();
        if (changed != 1) conflict();
        audit("VocabularyWordSetReordered", id, actor, expectedCollectionVersion, expectedCollectionVersion + 1, now);
        em.flush(); em.clear();
        return new MovedWordSet(id, collectionId, expectedCollectionVersion + 1, destination);
    }

    private void setPosition(long id, long collectionId, int before, int after, Instant now) {
        int changed = em.createQuery("""
                update WordSetEntity s set s.displayOrder=:after, s.updatedAt=:now
                where s.id=:id and s.collection.id=:collectionId and s.displayOrder=:before
                """).setParameter("after", after).setParameter("now", now).setParameter("id", id)
                .setParameter("collectionId", collectionId).setParameter("before", before).executeUpdate();
        if (changed != 1) conflict();
    }

    public record DeletedCollection(long id, int deletedVersion) {}

    /** Remove only a draft with no sets; never cascade into children or learning history. */
    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public DeletedCollection deleteEmptyCollection(long id, int expectedVersion, String actor) {
        requireWrite(actor);
        if (expectedVersion < 1) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        VocabularyCollectionEntity row = requireCollection(id, true);
        em.refresh(row);
        if (row.getContentVersion() != expectedVersion) conflict();
        boolean hasSets = !em.createQuery("select s.id from WordSetEntity s where s.collection.id=:id", Long.class)
                .setParameter("id", id).setMaxResults(1).getResultList().isEmpty();
        if (row.isPublished() || hasSets) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        // This entity owns the join table. Removing its links must not remove shared categories.
        row.getCategories().clear();
        em.remove(row);
        // Version zero in the audit denotes absence, not a reusable content revision.
        audit("VocabularyCollectionDeleted", id, actor, expectedVersion, 0, Instant.now());
        em.flush();
        em.clear();
        return new DeletedCollection(id, expectedVersion);
    }

    public record DeletedWordSet(long id, long collectionId, int collectionVersion) {}

    /** Deliberately restricted: populated sets require coordination with learning snapshot creation. */
    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public DeletedWordSet deleteEmptyWordSet(long id, int expectedCollectionVersion, String actor) {
        requireWrite(actor);
        if (expectedCollectionVersion < 1) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        WordSetEntity row = requireWordSet(id);
        long collectionId = row.getCollection().getId();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent);
        em.refresh(row, LockModeType.PESSIMISTIC_WRITE);
        if (!row.getCollection().getId().equals(collectionId)
                || parent.getContentVersion() != expectedCollectionVersion) conflict();
        // Never cascade into learner data. Even terminal/expired source references block deletion.
        boolean hasWords = !em.createQuery("select w.id from WordEntity w where w.wordSet.id=:id", Long.class)
                .setParameter("id", id).setMaxResults(1).getResultList().isEmpty();
        boolean hasHistory = !em.createQuery("select s.id from PracticeSessionEntity s where s.source='WORD_SET' and s.sourceId=:id", UUID.class)
                .setParameter("id", id).setMaxResults(1).getResultList().isEmpty();
        if (parent.isPublished() || hasWords || hasHistory) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        Instant now = Instant.now();
        em.remove(row);
        int changed = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", collectionId)
                .setParameter("version", expectedCollectionVersion).executeUpdate();
        if (changed != 1) conflict();
        audit("VocabularyWordSetDeleted", id, actor, expectedCollectionVersion, expectedCollectionVersion + 1, now);
        em.flush();
        em.clear();
        return new DeletedWordSet(id, collectionId, collection(collectionId).contentVersion());
    }

    private WordSetEntity requireWordSet(long id) {
        WordSetEntity row = em.find(WordSetEntity.class, id);
        if (row == null) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        return row;
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public WordContent createWord(long wordSetId, AdminWordCreateDraft input, String actor) {
        requireWrite(actor);
        if (input == null) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        AdminWordCreateDraft draft = input.validated();
        WordSetEntity set = requireWordSet(wordSetId);
        long collectionId = set.getCollection().getId();
        VocabularyCollectionEntity parent = requireCollection(collectionId, true);
        em.refresh(parent);
        em.refresh(set, LockModeType.PESSIMISTIC_WRITE);
        if (!set.getCollection().getId().equals(collectionId)
                || parent.getContentVersion() != draft.expectedCollectionVersion()) conflict();
        Instant now = Instant.now();
        WordEntity word = WordEntity.createCore(set, draft.word(), draft.meaning(), now);
        word.initializeContent(draft.pronunciation(), draft.exampleSentence(), draft.audioUrl(), draft.imageUrl(), draft.partOfSpeech(), draft.level(), draft.pronunciationUs(), draft.pronunciationUk(), draft.audioUsUrl(), draft.audioUkUrl(), draft.exampleTranslation(), draft.exampleAudioUrl(), draft.definitionEn());
        em.persist(word);
        int changed = em.createQuery("""
                update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now
                where c.id=:id and c.contentVersion=:version
                """).setParameter("now", now).setParameter("id", collectionId)
                .setParameter("version", draft.expectedCollectionVersion()).executeUpdate();
        if (changed != 1) conflict();
        audit("VocabularyWordCreated", word.getId(), actor, 0, 1, now);
        em.flush();
        long id = word.getId();
        em.clear();
        return word(id);
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public WordContent updateWord(long id, AdminContentDraft input, String actor) {
        requireWrite(actor);
        AdminContentDraft draft = input.validated();
        WordEntity initial = requireWord(id);
        long collectionId = initial.getWordSet().getCollection().getId();
        requireCollection(collectionId, true);
        // Refresh under the parent lock; another admin may have committed while we waited.
        em.refresh(initial, LockModeType.PESSIMISTIC_WRITE);
        if (initial.getContentVersion() != draft.expectedVersion()) conflict();
        // This editor cannot revalidate server-owned answer variants or cloze offsets.
        // Reject dependent text changes rather than silently retaining stale or deleting metadata.
        boolean hasAnswers = initial.getAcceptedAnswers() != null && !initial.getAcceptedAnswers().isBlank();
        boolean hasCloze = initial.getClozeSpans() != null && !initial.getClozeSpans().isBlank();
        if (((hasAnswers || hasCloze) && !java.util.Objects.equals(initial.getWord(), draft.word()))
                || (hasCloze && !java.util.Objects.equals(initial.getExampleSentence(), draft.exampleSentence()))) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        Instant now = Instant.now();
        int changed = em.createQuery("""
                update WordEntity w set w.word=:word, w.meaning=:meaning,
                w.pronunciation=:pronunciation, w.exampleSentence=:exampleSentence,
                w.audioUrl=:audioUrl, w.imageUrl=:imageUrl, w.partOfSpeech=:partOfSpeech,
                w.pronunciationUs=:pronunciationUs, w.pronunciationUk=:pronunciationUk,
                w.audioUsUrl=:audioUsUrl, w.audioUkUrl=:audioUkUrl,
                w.exampleTranslation=:exampleTranslation, w.exampleAudioUrl=:exampleAudioUrl,
                w.definitionEn=:definitionEn, w.contentVersion=w.contentVersion+1, w.updatedAt=:now
                where w.id=:id and w.contentVersion=:version
                """)
                .setParameter("word", draft.word()).setParameter("meaning", draft.meaning())
                .setParameter("pronunciation", draft.pronunciation())
                .setParameter("exampleSentence", draft.exampleSentence())
                .setParameter("audioUrl", draft.audioUrl()).setParameter("imageUrl", draft.imageUrl())
                .setParameter("partOfSpeech", draft.partOfSpeech())
                .setParameter("pronunciationUs", draft.pronunciationUs())
                .setParameter("pronunciationUk", draft.pronunciationUk())
                .setParameter("audioUsUrl", draft.audioUsUrl()).setParameter("audioUkUrl", draft.audioUkUrl())
                .setParameter("exampleTranslation", draft.exampleTranslation())
                .setParameter("exampleAudioUrl", draft.exampleAudioUrl()).setParameter("definitionEn", draft.definitionEn())
                .setParameter("now", now).setParameter("id", id).setParameter("version", draft.expectedVersion())
                .executeUpdate();
        if (changed != 1) conflict();
        em.createQuery("update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now where c.id=:id")
                .setParameter("now", now).setParameter("id", collectionId).executeUpdate();
        audit("VocabularyWordEdited", id, actor, draft.expectedVersion(), draft.expectedVersion() + 1, now);
        em.flush();
        em.clear();
        return word(id);
    }

    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public Publication publish(long id, int expectedVersion, boolean published, String actor) {
        requireWrite(actor);
        if (expectedVersion < 1) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        VocabularyCollectionEntity row = requireCollection(id, true);
        em.refresh(row);
        if (row.getContentVersion() != expectedVersion) conflict();
        if (published) {
            if ("MULTI".equals(row.getLevel())) requireClassifiedUnits(id);
            // SQL TRIM only removes spaces on supported databases, not tabs/newlines.
            // Validate scalar pages with Java whitespace semantics; keep memory bounded
            // and the existing parent lock throughout validation and publication.
            long afterId = 0;
            boolean hasWords = false;
            while (true) {
                var page = em.createQuery("""
                        select w.id, w.word, w.meaning from WordEntity w
                        where w.wordSet.collection.id=:id and w.id>:afterId order by w.id
                        """, Object[].class).setParameter("id", id).setParameter("afterId", afterId)
                        .setMaxResults(100).getResultList();
                if (page.isEmpty()) break;
                hasWords = true;
                for (Object[] word : page) {
                    String text = (String) word[1];
                    String meaning = (String) word[2];
                    if (text == null || text.isBlank() || meaning == null || meaning.isBlank()) {
                        throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
                    }
                    afterId = ((Number) word[0]).longValue();
                }
            }
            if (!hasWords) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        Instant now = Instant.now();
        em.createQuery("""
                update VocabularyCollectionEntity c set c.published=:published,
                c.contentVersion=c.contentVersion+1, c.updatedAt=:now where c.id=:id
                """).setParameter("published", published).setParameter("now", now).setParameter("id", id).executeUpdate();
        audit(published ? "VocabularyCollectionPublished" : "VocabularyCollectionUnpublished",
                id, actor, expectedVersion, expectedVersion + 1, now);
        em.flush();
        em.clear();
        return collection(id);
    }

    private void requireClassifiedUnits(long collectionId) {
        Long missing = em.createQuery("select count(s) from WordSetEntity s where s.collection.id=:id and "
                + "(s.cefrLevel is null or s.cefrLevel not in ('A1','A2','B1','B2','C1','C2'))", Long.class)
                .setParameter("id", collectionId).getSingleResult();
        if (missing > 0) throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
    }

    private VocabularyCollectionEntity requireCollection(long id, boolean lock) {
        VocabularyCollectionEntity row = lock
                ? em.find(VocabularyCollectionEntity.class, id, LockModeType.PESSIMISTIC_WRITE)
                : em.find(VocabularyCollectionEntity.class, id);
        if (row == null) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        return row;
    }

    private WordEntity requireWord(long id) {
        WordEntity row = em.find(WordEntity.class, id);
        if (row == null) throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        return row;
    }

    private WordContent projection(WordEntity w) {
        return new WordContent(w.getId(), w.getWordSet().getCollection().getId(), new AdminContentDraft(
                w.getContentVersion(), w.getWord(), w.getMeaning(), w.getPronunciation(), w.getExampleSentence(),
                w.getAudioUrl(), w.getImageUrl(), w.getPartOfSpeech(), w.getLevel(), w.getPronunciationUs(),
                w.getPronunciationUk(), w.getAudioUsUrl(), w.getAudioUkUrl(), w.getExampleTranslation(),
                w.getExampleAudioUrl(), w.getDefinitionEn()));
    }

    private void requireWrite(String actor) {
        if (actor == null || actor.isBlank()) throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        if (!writesEnabled) throw new AppException(VocabularyErrorCode.WRITES_DISABLED);
    }

    private static void conflict() { throw new AppException(VocabularyErrorCode.REVISION_CONFLICT); }

    private void audit(String type, long id, String actor, int before, int after, Instant now) {
        VocabularyOutboxEntity event = new VocabularyOutboxEntity();
        event.setEventId(UUID.randomUUID());
        event.setEventType(type);
        event.setSchemaVersion(1);
        event.setAggregateId(Long.toString(id));
        try {
            event.setPayload(mapper.writeValueAsString(Map.of(
                    "actorUserId", actor, "targetId", id, "beforeVersion", before, "afterVersion", after)));
        } catch (JsonProcessingException ex) {
            throw new IllegalStateException("Cannot serialize catalog audit", ex);
        }
        event.setOccurredAt(now);
        event.setCreatedAt(now);
        event.setAttempts(0);
        em.persist(event);
    }
}
