package com.example.tnenglish.listening.repository;

import com.example.tnenglish.listening.entity.DictationTopicEntity;
import com.example.tnenglish.listening.entity.DictationTopicSyncState;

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
    public DictationTopicProjection(@org.springframework.beans.factory.annotation.Qualifier("dictationEntityManager") EntityManager em) { this.em = em; }
    @Transactional("dictationTransactions")
    @com.example.tnenglish.common.cache.CatalogChanged
    public void apply(TopicSnapshot snapshot) {
        snapshot.validate();
        var state = em.find(DictationTopicSyncState.class, 1, LockModeType.PESSIMISTIC_WRITE);
        if (state == null) throw new IllegalStateException("Topic migration required");
        if (snapshot.revision() < state.getRevision()) return;
        var ids=snapshot.topics().stream().map(TopicSnapshot.Topic::id).toList();
        var existing=new java.util.HashMap<Long,DictationTopicEntity>();
        for(int from=0;from<ids.size();from+=500){
            em.createQuery("select t from DictationTopicEntity t where t.id in :ids",DictationTopicEntity.class)
                    .setParameter("ids",ids.subList(from,Math.min(from+500,ids.size()))).getResultList().forEach(t->existing.put(t.getId(),t));
        }
        for (var topic : snapshot.topics()) {
            var row = existing.get(topic.id());
            if (row == null) { row = new DictationTopicEntity(); row.apply(topic); em.persist(row); }
            else row.apply(topic);
        }
        state.applied(snapshot.revision());
        em.flush();
    }
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
    public SyncStatus status() {
        var state = em.find(DictationTopicSyncState.class, 1);
        return state == null ? new SyncStatus(-1, null) : new SyncStatus(state.getRevision(), state.getLastSuccess());
    }
    public record SyncStatus(long revision, java.time.Instant lastSuccess) {}
    @Transactional(transactionManager = "dictationTransactions", readOnly = true)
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
