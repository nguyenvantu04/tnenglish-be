package com.example.tnenglish.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

@Service
public class TopicService {
    private final EntityManager em;
    private final TopicRepository categories;

    public TopicService(EntityManager em, TopicRepository categories) {
        this.em = em;
        this.categories = categories;
    }

    public record Draft(@NotBlank @Size(max = 100) String name, @Size(max = 100) String nameEn,
                        @Size(max = 500) String description,
                        @NotNull @PositiveOrZero Long expectedVersion) {}
    public record Status(@NotNull Boolean active, @NotNull @PositiveOrZero Long expectedVersion) {}

    /** All topic writers lock this singleton FIRST. Legacy series categories are independent. */
    public TopicRevision lockRevision() {
        TopicRevision row = em.find(TopicRevision.class, 1, LockModeType.PESSIMISTIC_WRITE);
        if (row == null) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Topic migration required");
        return row;
    }

    @Transactional(readOnly = true)
    public TopicSnapshot snapshot() {
        // A read lock prevents a metadata write/revision change while building the snapshot.
        TopicRevision row = em.find(TopicRevision.class, 1, LockModeType.PESSIMISTIC_READ);
        if (row == null) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Topic migration required");
        return new TopicSnapshot(1, row.getRevision(), categories.findAll().stream()
                .sorted(java.util.Comparator.comparing(TopicEntity::getId)).map(TopicService::view).toList());
    }

    @Transactional
    public TopicSnapshot.Topic create(Draft draft, String actor) {
        TopicRevision revision = lockRevision();
        ensureName(draft.name(), null);
        TopicEntity row = TopicEntity.builder().name(draft.name().trim()).nameEn(trim(draft.nameEn()))
                .description(trim(draft.description())).slug(slug(draft.name())).build();
        row = categories.saveAndFlush(row);
        revision.advance();
        audit(row, actor, "CREATE");
        return view(row);
    }

    @Transactional
    public TopicSnapshot.Topic update(long id, Draft draft, String actor) {
        TopicRevision revision = lockRevision();
        TopicEntity row = require(id, draft.expectedVersion());
        ensureName(draft.name(), row.getName());
        row.setName(draft.name().trim());
        row.setNameEn(trim(draft.nameEn()));
        row.setDescription(trim(draft.description()));
        categories.flush();
        revision.advance();
        audit(row, actor, "EDIT");
        return view(row);
    }

    @Transactional
    public TopicSnapshot.Topic status(long id, Status input, String actor) {
        TopicRevision revision = lockRevision();
        TopicEntity row = require(id, input.expectedVersion());
        if (row.isActive() != input.active()) {
            row.setActive(input.active());
            categories.flush();
            revision.advance();
            audit(row, actor, input.active() ? "REACTIVATE" : "RETIRE");
        }
        return view(row);
    }

    @Transactional(readOnly = true)
    public List<TopicSnapshot.Topic> validate(List<Long> ids) {
        if (ids == null || ids.size() > 100 || ids.stream().anyMatch(id -> id == null || id <= 0))
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid topic IDs");
        var rows = categories.findAllById(ids.stream().distinct().toList());
        if (rows.size() != ids.stream().distinct().count() || rows.stream().anyMatch(row -> !row.isActive()))
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Topic missing or retired");
        return rows.stream().map(TopicService::view).toList();
    }

    private TopicEntity require(long id, Long version) {
        TopicEntity row = categories.findById(id).orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND));
        if (!java.util.Objects.equals(row.getTopicVersion(), version))
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Topic changed; reload before editing");
        return row;
    }

    private void ensureName(String name, String current) {
        if ((current == null || !current.equalsIgnoreCase(name.trim())) && categories.existsByNameIgnoreCase(name.trim()))
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Topic name already exists");
    }

    private void audit(TopicEntity row, String actor, String action) {
        em.persist(new TopicAudit(row.getId(), actor, action, row.getTopicVersion(), Instant.now()));
    }

    public static TopicSnapshot.Topic view(TopicEntity row) {
        return new TopicSnapshot.Topic(row.getId(), row.getName(), row.getNameEn(), row.getSlug(),
                row.getDescription(), row.isActive(), row.getTopicVersion());
    }

    public static String slug(String name) {
        String stem = java.text.Normalizer.normalize(name, java.text.Normalizer.Form.NFD)
                .replaceAll("\\p{M}+", "").toLowerCase(Locale.ROOT).replace('đ', 'd')
                .replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
        if (stem.isBlank()) stem = "topic";
        return stem.substring(0, Math.min(60, stem.length())) + "-" + UUID.randomUUID().toString().replace("-", "");
    }

    private static String trim(String s) { return s == null || s.isBlank() ? null : s.trim(); }
}
