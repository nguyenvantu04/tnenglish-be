package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCollectionEntity;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyOutboxEntity;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import java.time.Instant;
import java.util.List;
import java.util.Map;

@Service
@Profile("!test")
public class VocabularyCollectionTopics {
    @PersistenceContext private EntityManager em;
    private final VocabularyTopicIntegration integration;
    private final VocabularyTopicProjection projection;
    private final ObjectMapper mapper;
    private final boolean writes;
    public VocabularyCollectionTopics(VocabularyTopicIntegration integration, VocabularyTopicProjection projection,
            ObjectMapper mapper, @Value("${app.vocabulary.admin-writes-enabled:false}") boolean writes) {
        this.integration = integration; this.projection = projection; this.mapper = mapper; this.writes = writes;
    }
    public record Assignment(long id, int expectedVersion, List<Long> topicIds, List<Long> unmappedCategoryIds) {}
    public record Draft(Integer expectedVersion, List<Long> topicIds) {}
    @Transactional(readOnly = true)
    public Assignment get(long id) {
        var row = require(id, false);
        var ids = em.createQuery("select l.topicId from CollectionTopicLink l where l.collectionId=:id order by l.topicId", Long.class)
                .setParameter("id", id).getResultList();
        return new Assignment(id, row.getContentVersion(), ids, List.of());
    }
    @Transactional
    @com.example.tnenglish.common.cache.CatalogChanged
    public Assignment save(long id, Draft draft, String actor) {
        if (!writes) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Admin writes disabled");
        if (draft == null || draft.expectedVersion() == null || draft.expectedVersion() < 1 || draft.topicIds() == null
                || draft.topicIds().size() > 100 || draft.topicIds().stream().anyMatch(t -> t == null || t <= 0))
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        var ids = draft.topicIds().stream().distinct().toList();
        // Validate additions only: retired topics already linked must remain preservable.
        var before = get(id);
        var additions = ids.stream().filter(t -> !before.topicIds().contains(t)).toList();
        integration.validate(additions);
        projection.resolve(additions);
        var row = require(id, true);
        em.refresh(row);
        if (row.getContentVersion() != draft.expectedVersion()) throw new ResponseStatusException(HttpStatus.CONFLICT, "Reload collection");
        // Independent links: legacy book/series categories are never touched.
        em.createQuery("delete from CollectionTopicLink l where l.collectionId=:id").setParameter("id", id).executeUpdate();
        ids.forEach(topicId -> em.persist(new CollectionTopicLink(id, topicId)));
        int changed = em.createQuery("update VocabularyCollectionEntity c set c.contentVersion=c.contentVersion+1, c.updatedAt=:now where c.id=:id and c.contentVersion=:version")
                .setParameter("now", Instant.now()).setParameter("id", id).setParameter("version", draft.expectedVersion()).executeUpdate();
        if (changed != 1) throw new ResponseStatusException(HttpStatus.CONFLICT);
        try {
            var event = new VocabularyOutboxEntity();
            event.setEventId(java.util.UUID.randomUUID()); event.setEventType("VocabularyCollectionTopicsEdited");
            event.setSchemaVersion(1); event.setAggregateId(Long.toString(id));
            event.setPayload(mapper.writeValueAsString(Map.of("actor", actor, "topicIds", ids, "version", draft.expectedVersion()+1)));
            event.setOccurredAt(Instant.now()); event.setCreatedAt(Instant.now()); event.setAttempts(0);
            em.persist(event);
        } catch (com.fasterxml.jackson.core.JsonProcessingException ex) { throw new IllegalStateException(ex); }
        em.flush(); em.clear();
        return get(id);
    }
    private VocabularyCollectionEntity require(long id, boolean lock) {
        var row = lock ? em.find(VocabularyCollectionEntity.class, id, LockModeType.PESSIMISTIC_WRITE)
                : em.find(VocabularyCollectionEntity.class, id);
        if (row == null) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        return row;
    }
}
