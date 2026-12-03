package com.example.tnenglish.common.classification;

import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

/** Service-local reference data and optional learning goals; never converts practice scores into CEFR. */
public final class ClassificationCatalog {
    private final JdbcTemplate jdbc;
    private final TransactionTemplate transaction;
    private final String kind;
    private final String table;
    private final String publicPredicate;
    private final String schema;

    public ClassificationCatalog(JdbcTemplate jdbc, PlatformTransactionManager manager, String kind, String table, String publicPredicate) {
        this(jdbc, manager, kind, table, publicPredicate, "dbo");
    }

    public ClassificationCatalog(JdbcTemplate jdbc, PlatformTransactionManager manager, String kind, String table, String publicPredicate, String schema) {
        if (!List.of("dbo", "dictation", "shadowing").contains(schema))
            throw new IllegalArgumentException("Unsupported classification schema");
        if (!List.of("vocabulary_sets", "dictation_lessons", "shadowing_lessons", "speaking_scenarios").contains(table))
            throw new IllegalArgumentException("Unsupported content table");
        this.jdbc = jdbc;
        this.transaction = new TransactionTemplate(manager);
        this.kind = kind;
        this.table = schema + "." + table;
        this.schema = schema;
        this.publicPredicate = publicPredicate;
    }

    public record Level(String code, int sortOrder, String nameVi, String nameEn, String descriptionVi, String descriptionEn, String referenceUrl) {}
    public record Goal(String code, int sortOrder, String nameVi, String nameEn, String descriptionVi, String descriptionEn) {}
    public record Assignment(String contentId, List<String> goalCodes, String levelBasis, String evidence, long version) {}
    public record Metadata(List<Level> levels, List<Goal> goals, List<Assignment> assignments) {}
    public record Draft(List<String> goalCodes, Long expectedVersion) {}

    public Metadata metadata() {
        var levels = jdbc.query("SELECT code,sort_order,name_vi,name_en,description_vi,description_en,reference_url FROM " + schema + ".cefr_levels ORDER BY sort_order",
                (rs, i) -> new Level(rs.getString(1),rs.getInt(2),rs.getString(3),rs.getString(4),rs.getString(5),rs.getString(6),rs.getString(7)));
        var goals = jdbc.query("SELECT code,sort_order,name_vi,name_en,description_vi,description_en FROM " + schema + ".learning_goals ORDER BY sort_order",
                (rs, i) -> new Goal(rs.getString(1),rs.getInt(2),rs.getString(3),rs.getString(4),rs.getString(5),rs.getString(6)));
        // Only published IDs are public. Full evidence is restricted to the administrator endpoint.
        var ids = jdbc.queryForList("SELECT CONVERT(nvarchar(100),id) FROM " + table + " WHERE " + publicPredicate, String.class);
        var links = jdbc.query("SELECT g.content_id,g.goal_code FROM " + schema + ".content_learning_goals g JOIN " + table
                        + " c ON CONVERT(nvarchar(100),c.id)=g.content_id WHERE g.content_kind=? AND " + publicPredicate,
                (rs,i) -> new String[]{rs.getString(1),rs.getString(2)}, kind);
        var byId = new java.util.HashMap<String, java.util.ArrayList<String>>();
        for (var link : links) byId.computeIfAbsent(link[0], ignored -> new java.util.ArrayList<>()).add(link[1]);
        return new Metadata(levels, goals, ids.stream().map(id -> new Assignment(id,
                List.copyOf(byId.getOrDefault(id, new java.util.ArrayList<>())), null, null, 0)).toList());
    }

    public Assignment assignment(String id) {
        requireContent(id, false);
        var codes = goalCodes(id);
        String currentLevel = jdbc.queryForObject("SELECT level FROM " + table + " WHERE CONVERT(nvarchar(100),id)=?", String.class, id);
        var rows = jdbc.query("SELECT level_basis,evidence,classification_version,reviewed_level FROM " + schema + ".content_classifications WHERE content_kind=? AND content_id=?",
                (rs,i) -> {
                    boolean current = java.util.Objects.equals(currentLevel, rs.getString(4));
                    return new Assignment(id, codes, current ? rs.getString(1) : "UNREVIEWED",
                            current ? rs.getString(2) : null, rs.getLong(3));
                }, kind, id);
        return rows.isEmpty() ? new Assignment(id, codes, "UNREVIEWED", null, 0) : rows.getFirst();
    }

    public Assignment update(String id, Draft draft, String actor) {
        if (draft == null || draft.expectedVersion() == null || draft.expectedVersion() < 0 || draft.expectedVersion() == Long.MAX_VALUE || draft.goalCodes() == null
                || draft.goalCodes().size() > 10 || draft.goalCodes().stream().anyMatch(code -> code == null || !code.matches("[A-Z_]{2,30}"))
                || draft.goalCodes().stream().distinct().count() != draft.goalCodes().size() || actor == null || actor.isBlank())
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        return transaction.execute(status -> {
            requireContent(id, true);
            Assignment before = assignment(id);
            if (before.version() != draft.expectedVersion()) throw new ResponseStatusException(HttpStatus.CONFLICT, "Classification changed; reload");
            if(!draft.goalCodes().isEmpty()){
                var known=jdbc.queryForList("SELECT code FROM " + schema + ".learning_goals WHERE code IN ("
                        +String.join(",",java.util.Collections.nCopies(draft.goalCodes().size(),"?"))+")",String.class,draft.goalCodes().toArray());
                if(known.size()!=draft.goalCodes().size())throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Unknown learning goal");
            }
            if (jdbc.queryForObject("SELECT COUNT(*) FROM " + schema + ".content_classifications WHERE content_kind=? AND content_id=?", Integer.class, kind, id) == 0)
                jdbc.update("INSERT " + schema + ".content_classifications(content_kind,content_id,level_basis,evidence,classification_version) VALUES(?,?,'UNREVIEWED',NULL,0)",kind,id);
            jdbc.update("DELETE FROM " + schema + ".content_learning_goals WHERE content_kind=? AND content_id=?",kind,id);
            jdbc.batchUpdate("INSERT " + schema + ".content_learning_goals(content_kind,content_id,goal_code) VALUES(?,?,?)",
                    draft.goalCodes().stream().map(code->new Object[]{kind,id,code}).toList());
            jdbc.update("UPDATE " + schema + ".content_classifications SET classification_version=classification_version+1 WHERE content_kind=? AND content_id=?",kind,id);
            jdbc.update("INSERT " + schema + ".content_classification_audit(content_kind,content_id,actor,goal_codes,classification_version) VALUES(?,?,?,?,?)",
                    kind,id,actor,String.join(",",draft.goalCodes()),before.version()+1);
            return assignment(id);
        });
    }

    private List<String> goalCodes(String id) {
        return jdbc.queryForList("SELECT goal_code FROM " + schema + ".content_learning_goals WHERE content_kind=? AND content_id=? ORDER BY goal_code",String.class,kind,id);
    }

    private void requireContent(String id, boolean lock) {
        boolean validId = "SPEAKING".equals(kind)
                ? id != null && id.matches("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
                : id != null && id.matches("[1-9][0-9]{0,18}");
        if (!validId) throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        Integer count = jdbc.queryForObject("SELECT COUNT(*) FROM " + table + (lock ? " WITH(UPDLOCK,HOLDLOCK)" : "")
                + " WHERE CONVERT(nvarchar(100),id)=?",Integer.class,id);
        if (count == null || count != 1) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
    }
}
