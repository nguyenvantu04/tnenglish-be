package com.example.tnenglish.common.topics;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;

import java.text.Normalizer;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

/** Shared implementation, never shared storage: each service supplies its own datasource/transaction manager. */
public final class ModuleTopicStore {
    private final JdbcTemplate jdbc;
    private final TransactionTemplate transaction;
    private final String topicsTable;
    private final String auditTable;
    private static final String COLUMNS = "id,name,name_en,slug,description,is_active,topic_version";

    public ModuleTopicStore(JdbcTemplate jdbc, PlatformTransactionManager manager) {
        this(jdbc, manager, "dbo");
    }

    public ModuleTopicStore(JdbcTemplate jdbc, PlatformTransactionManager manager, String schema) {
        if (!List.of("dbo", "dictation", "shadowing", "reading", "writing").contains(schema))
            throw new IllegalArgumentException("Unsupported module schema");
        this.jdbc = jdbc;
        this.transaction = new TransactionTemplate(manager);
        this.topicsTable = schema + ".module_topics";
        this.auditTable = schema + ".module_topic_audit";
    }

    public record Draft(String name, String nameEn, String description, Long expectedVersion) {}
    public record Status(Boolean active, Long expectedVersion) {}
    public record Page(List<TopicSnapshot.Topic> items, int page, int size, long totalElements,
                       int totalPages, boolean hasNext, boolean hasPrevious) {}

    public Page list(String keyword, int page, int size, boolean activeOnly) {
        if (page < 0 || size < 1 || size > 200 || (long) page * size > Integer.MAX_VALUE)
            throw error(HttpStatus.BAD_REQUEST, "Invalid page");
        String term = keyword == null ? "" : keyword.strip();
        if (term.length() > 100) throw error(HttpStatus.BAD_REQUEST, "Invalid keyword");
        // CHARINDEX treats percent/underscore/brackets as literal input, not SQL wildcard syntax.
        String where = " WHERE (?=0 OR is_active=1) AND (?='' OR CHARINDEX(?,name)>0 OR CHARINDEX(?,COALESCE(name_en,''))>0)";
        Object[] args = {activeOnly ? 1 : 0, term, term, term};
        long count = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM " + topicsTable + where, Long.class, args);
        var items = jdbc.query("SELECT " + COLUMNS + " FROM " + topicsTable + where
                        + " ORDER BY name,id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY", ModuleTopicStore::row,
                activeOnly ? 1 : 0, term, term, term, (long) page * size, size);
        int pages = Math.toIntExact((count + size - 1) / size);
        return new Page(items, page, size, count, pages, page + 1 < pages, page > 0);
    }

    public List<TopicSnapshot.Topic> all() {
        return jdbc.query("SELECT " + COLUMNS + " FROM " + topicsTable + " ORDER BY name,id", ModuleTopicStore::row);
    }

    public TopicSnapshot.Topic create(Draft draft, String actor) {
        validateDraft(draft);
        return write(() -> {
            String name = draft.name().strip();
            Long id = jdbc.queryForObject("INSERT " + topicsTable + "(name,name_en,slug,description,is_active,topic_version) OUTPUT inserted.id VALUES(?,?,?,?,1,0)",
                    Long.class, name, optional(draft.nameEn()), slug(name), optional(draft.description()));
            audit(id, actor, "CREATE", 0);
            return one(id);
        });
    }

    public TopicSnapshot.Topic update(long id, Draft draft, String actor) {
        validateDraft(draft);
        return write(() -> {
            int changed = jdbc.update("UPDATE " + topicsTable + " SET name=?,name_en=?,description=?,topic_version=topic_version+1 WHERE id=? AND topic_version=?",
                    draft.name().strip(), optional(draft.nameEn()), optional(draft.description()), id, draft.expectedVersion());
            requireChanged(id, changed);
            var result = one(id);
            audit(id, actor, "EDIT", result.version());
            return result;
        });
    }

    public TopicSnapshot.Topic status(long id, Status status, String actor) {
        if (status == null || status.active() == null || status.expectedVersion() == null || status.expectedVersion() < 0)
            throw error(HttpStatus.BAD_REQUEST, "Invalid status");
        return write(() -> {
            int changed = jdbc.update("UPDATE " + topicsTable + " SET is_active=?,topic_version=topic_version+1 WHERE id=? AND topic_version=?",
                    status.active(), id, status.expectedVersion());
            requireChanged(id, changed);
            var result = one(id);
            audit(id, actor, status.active() ? "REACTIVATE" : "RETIRE", result.version());
            return result;
        });
    }

    /** Validate additions only at the assignment boundary; existing retired assignments remain preservable. */
    public void validate(List<Long> ids) {
        if (ids == null || ids.size() > 100 || ids.stream().anyMatch(id -> id == null || id <= 0))
            throw error(HttpStatus.BAD_REQUEST, "Invalid category IDs");
        var unique=ids.stream().distinct().sorted().toList();
        if(unique.isEmpty())return;
        var rows=jdbc.queryForList("SELECT id,is_active FROM " + topicsTable + " WITH(UPDLOCK,HOLDLOCK) WHERE id IN ("
                +String.join(",",java.util.Collections.nCopies(unique.size(),"?"))+") ORDER BY id",unique.toArray());
        if(rows.size()!=unique.size() || rows.stream().anyMatch(r->!Boolean.TRUE.equals(r.get("is_active"))))
            throw error(HttpStatus.CONFLICT,"Category missing or retired; reload");
    }

    private TopicSnapshot.Topic one(long id) {
        var rows = jdbc.query("SELECT " + COLUMNS + " FROM " + topicsTable + " WHERE id=?", ModuleTopicStore::row, id);
        if (rows.isEmpty()) throw error(HttpStatus.NOT_FOUND, "Category not found");
        return rows.getFirst();
    }

    private void requireChanged(long id, int changed) {
        if (changed != 1) { one(id); throw error(HttpStatus.CONFLICT, "Category changed; reload before editing"); }
    }

    private <T> T write(java.util.function.Supplier<T> operation) {
        try { return transaction.execute(status -> operation.get()); }
        catch (DataIntegrityViolationException ex) { throw error(HttpStatus.CONFLICT, "Category name already exists or data changed"); }
    }

    private void audit(long id, String actor, String action, long version) {
        if (actor == null || actor.isBlank() || actor.length() > 200) throw error(HttpStatus.FORBIDDEN, "Administrator required");
        jdbc.update("INSERT " + auditTable + "(topic_id,actor,action,topic_version,created_at) VALUES(?,?,?,?,SYSUTCDATETIME())",
                id, actor, action, version);
    }

    private static void validateDraft(Draft draft) {
        if (draft == null || draft.name() == null || draft.name().isBlank() || draft.name().strip().length() > 100
                || (draft.nameEn() != null && draft.nameEn().length() > 100)
                || (draft.description() != null && draft.description().length() > 500)
                || draft.expectedVersion() == null || draft.expectedVersion() < 0)
            throw error(HttpStatus.BAD_REQUEST, "Invalid category");
    }

    private static TopicSnapshot.Topic row(java.sql.ResultSet rs, int index) throws java.sql.SQLException {
        return new TopicSnapshot.Topic(rs.getLong("id"), rs.getString("name"), rs.getString("name_en"),
                rs.getString("slug"), rs.getString("description"), rs.getBoolean("is_active"), rs.getLong("topic_version"));
    }
    private static String optional(String value) { return value == null || value.isBlank() ? null : value.strip(); }
    private static String slug(String name) {
        String stem = Normalizer.normalize(name, Normalizer.Form.NFD).replaceAll("\\p{M}+", "")
                .toLowerCase(Locale.ROOT).replace('đ', 'd').replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
        if (stem.isBlank()) stem = "category";
        return stem.substring(0, Math.min(60, stem.length())) + "-" + UUID.randomUUID().toString().replace("-", "");
    }
    private static ResponseStatusException error(HttpStatus status, String message) { return new ResponseStatusException(status, message); }
}
