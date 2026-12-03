package com.example.tnenglish.literacy.service;

import com.example.tnenglish.literacy.repository.WritingDb;
import com.example.tnenglish.literacy.exception.WritingFailure;
import org.springframework.stereotype.Service;
import java.util.*;
import static com.example.tnenglish.literacy.repository.WritingDb.*;
import static com.example.tnenglish.literacy.dto.WritingModels.*;

/** Classification only. Published documents and their grading rubric remain immutable. */
@Service
public class WritingTaskTypes {
    public record TaskType(UUID id, String code, Copy name, Copy description, int sortOrder, boolean active, long revision) {}
    public record SaveType(String code, Copy name, Copy description, int sortOrder, boolean active, long expectedRevision) {}
    private final WritingDb db;
    public WritingTaskTypes(WritingDb db) { this.db = db; }
    public List<TaskType> all() {
        return db.jdbc.query("SELECT * FROM writing.writing_task_types ORDER BY sort_order,code", (rs, n) ->
            new TaskType(UUID.fromString(rs.getString("id")), rs.getString("code"),
                new Copy(rs.getString("name_vi"), rs.getString("name_en")),
                new Copy(rs.getString("description_vi"), rs.getString("description_en")),
                rs.getInt("sort_order"), rs.getBoolean("active"), rs.getLong("row_revision")));
    }
    private TaskType get(UUID id) {
        return all().stream().filter(t -> t.id().equals(id)).findFirst()
            .orElseThrow(() -> new WritingFailure(404, "WRITING_TYPE_NOT_FOUND"));
    }
    public void validateSelection(String code, String previous, boolean publishing) {
        if (code == null || !code.matches("[A-Z][A-Z0-9_]{0,15}")) throw new WritingFailure(422, "WRITING_TYPE_INVALID");
        var rows = db.jdbc.queryForList("SELECT active FROM writing.writing_task_types WHERE code=?", code);
        if (rows.isEmpty()) throw new WritingFailure(422, "WRITING_TYPE_NOT_FOUND");
        if (!Boolean.TRUE.equals(rows.getFirst().get("active")) && (publishing || !Objects.equals(code, previous)))
            throw new WritingFailure(422, "WRITING_TYPE_INACTIVE");
    }
    public TaskType save(UUID id, String user, String key, SaveType body) {
        if (body == null || body.code() == null || !body.code().matches("[A-Z][A-Z0-9_]{0,15}") || body.sortOrder() < 0 || body.sortOrder() > 9999 || body.expectedRevision() < 0)
            throw new WritingFailure(422, "WRITING_TYPE_INVALID");
        copy(body.name(), 1, 100); copy(body.description(), 0, 600);
        Receipt receipt = db.transaction(() -> {
            db.lock("domain");
            return db.operation(user, id == null ? "TYPE_CREATE" : "TYPE_SAVE", id == null ? "TYPE_CREATE" : id.toString(), key, body, () -> {
                UUID target = id == null ? UUID.randomUUID() : id;
                if (id == null) {
                    if (body.expectedRevision() != 0) throw new WritingFailure(409, "WRITING_REVISION_CONFLICT");
                    if (db.jdbc.queryForObject("SELECT COUNT(*) FROM writing.writing_task_types WHERE code=?", Integer.class, body.code()) > 0)
                        throw new WritingFailure(409, "WRITING_TYPE_DUPLICATE");
                    db.jdbc.update("INSERT writing.writing_task_types(id,code,name_vi,name_en,description_vi,description_en,sort_order,active) VALUES(?,?,?,?,?,?,?,?)", target.toString(), body.code(), body.name().vi().strip(), body.name().en().strip(), body.description().vi().strip(), body.description().en().strip(), body.sortOrder(), body.active());
                } else {
                    TaskType current = get(id); revision(current.revision(), body.expectedRevision());
                    if (!current.code().equals(body.code())) throw new WritingFailure(422, "WRITING_TYPE_CODE_IMMUTABLE");
                    db.jdbc.update("UPDATE writing.writing_task_types SET name_vi=?,name_en=?,description_vi=?,description_en=?,sort_order=?,active=?,row_revision=row_revision+1,updated_at=SYSUTCDATETIME() WHERE id=?", body.name().vi().strip(), body.name().en().strip(), body.description().vi().strip(), body.description().en().strip(), body.sortOrder(), body.active(), id.toString());
                }
                db.jdbc.update("INSERT writing.writing_task_type_audit(type_id,actor,action,revision,document_json) VALUES(?,?,?,?,?)", target.toString(), user, id == null ? "CREATE" : "SAVE", id == null ? 0 : body.expectedRevision()+1, db.encode(body));
                return new Receipt(target, id == null ? 0 : body.expectedRevision()+1, "TYPE_SAVED", null);
            });
        });
        return get(receipt.id());
    }
    private static void copy(Copy c, int min, int max) {
        if (c == null || c.vi() == null || c.en() == null || c.vi().strip().length() < min || c.en().strip().length() < min || c.vi().length() > max || c.en().length() > max)
            throw new WritingFailure(422, "WRITING_TYPE_INVALID");
    }
}
