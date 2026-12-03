package com.example.tnenglish.listening.controller;

import com.example.tnenglish.listening.entity.DictationLessonTopic;
import com.example.tnenglish.listening.repository.DictationTopicProjection;
import com.example.tnenglish.listening.service.DictationTopicIntegration;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.listening.entity.DictationLesson;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.util.List;

@RestController
@RequestMapping("/admin/dictation-lessons/topics")
@PreAuthorize("hasRole('ADMIN')")
public class DictationTopicsController {
    private final EntityManager em;
    private final DictationTopicIntegration integration;
    private final DictationTopicProjection projection;
    public DictationTopicsController(@org.springframework.beans.factory.annotation.Qualifier("dictationEntityManager") EntityManager em, DictationTopicIntegration integration, DictationTopicProjection projection) {
        this.em = em; this.integration = integration; this.projection = projection;
    }
    public record Assignment(long id, Long topicId, long expectedVersion) {}
    public record Draft(Long topicId, Long expectedVersion) {}
    @GetMapping("/sync")
    public ApiResponse<DictationTopicIntegration.Status> status() { return ApiResponse.success("Đồng bộ chủ đề", integration.status()); }
    @PostMapping("/sync")
    public ApiResponse<DictationTopicIntegration.Status> sync() { integration.sync(); return status(); }
    @GetMapping("/{id}") @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public ApiResponse<Assignment> get(@PathVariable long id) {
        if (em.find(DictationLesson.class, id) == null) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        var row = em.find(DictationLessonTopic.class, id);
        return ApiResponse.success("Chủ đề bài nghe", new Assignment(id, row == null ? null : row.getTopicId(), row == null ? 0 : row.getVersion()));
    }
    @PutMapping("/{id}") @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public ApiResponse<Assignment> save(@PathVariable long id, @RequestBody Draft draft) {
        if (draft == null || draft.expectedVersion() == null || draft.expectedVersion() < 0
                || (draft.topicId() != null && draft.topicId() <= 0)) throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        var ids = draft.topicId() == null ? List.<Long>of() : List.of(draft.topicId());
        var before = em.find(DictationLessonTopic.class, id);
        if (before == null || !java.util.Objects.equals(before.getTopicId(), draft.topicId())) {
            integration.validate(ids); projection.resolve(ids);
        }
        // Serialize first assignment as well; never rebuild sentences to change a topic.
        if (em.find(DictationLesson.class, id, LockModeType.PESSIMISTIC_WRITE) == null)
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        if (before != null) em.refresh(before);
        var row = em.find(DictationLessonTopic.class, id);
        boolean first = row == null;
        if (first) {
            if (draft.expectedVersion() != 0) throw new ResponseStatusException(HttpStatus.CONFLICT, "Reload lesson");
            row = new DictationLessonTopic(id); em.persist(row); em.flush();
        }
        if (row.getVersion() != draft.expectedVersion()) throw new ResponseStatusException(HttpStatus.CONFLICT, "Reload lesson");
        boolean changed = !java.util.Objects.equals(row.getTopicId(), draft.topicId());
        row.setTopicId(draft.topicId());
        // Dirty updates advance @Version automatically. Only a no-op needs an explicit bump.
        em.flush();
        if (!changed) {
            em.createQuery("update DictationLessonTopic t set t.version=t.version+1 where t.lessonId=:id and t.version=:version")
                    .setParameter("id", id).setParameter("version", row.getVersion()).executeUpdate();
            em.refresh(row);
        }
        return ApiResponse.success("Đã lưu chủ đề bài nghe", new Assignment(id, row.getTopicId(), row.getVersion()));
    }
}
