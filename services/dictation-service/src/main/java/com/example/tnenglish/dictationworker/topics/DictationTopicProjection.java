package com.example.tnenglish.dictationworker.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.List;

@Service

public class DictationTopicProjection {
    private final EntityManager em;
    public DictationTopicProjection(EntityManager em) { this.em = em; }
    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public void apply(TopicSnapshot snapshot) {
        snapshot.validate();
        var state = em.find(DictationTopicSyncState.class, 1, LockModeType.PESSIMISTIC_WRITE);
        if (state == null) throw new IllegalStateException("Topic migration required");
        if (snapshot.revision() < state.getRevision()) return;
        for (var topic : snapshot.topics()) {
            var row = em.find(DictationTopicEntity.class, topic.id());
            if (row == null) { row = new DictationTopicEntity(); row.apply(topic); em.persist(row); }
            else row.apply(topic);
        }
        state.applied(snapshot.revision());
        em.flush();
    }
    @Transactional(readOnly = true)
    public SyncStatus status() {
        var state = em.find(DictationTopicSyncState.class, 1);
        return state == null ? new SyncStatus(-1, null) : new SyncStatus(state.getRevision(), state.getLastSuccess());
    }
    public record SyncStatus(long revision, java.time.Instant lastSuccess) {}
    @Transactional(readOnly = true)
    public List<DictationTopicEntity> resolve(List<Long> ids) {
        if (ids.isEmpty()) return List.of();
        var rows = em.createQuery("select c from DictationTopicEntity c where c.id in :ids", DictationTopicEntity.class)
                .setParameter("ids", ids).getResultList();
        if (rows.size() != ids.stream().distinct().count() || rows.stream().anyMatch(c -> !c.isActive()))
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,
                    "Topic projection not ready; sync and retry");
        return rows;
    }
}
