package com.example.tnenglish.speakingservice.catalog;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.common.topics.TopicOwnerClient;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.operations.AdminAuditEntity;
import com.example.tnenglish.speakingservice.operations.AdminAuditRepository;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
public class CatalogService {
    private static final Set<String> LEVELS = Set.of("A1", "A2", "B1", "B2");
    private final ScenarioRepository scenarios;
    private final ScenarioVersionRepository versions;
    private final SpeakingProperties properties;
    private final ObjectMapper mapper;
    private final TopicOwnerClient topics;
    private final AdminAuditRepository audits;

    public CatalogService(ScenarioRepository scenarios, ScenarioVersionRepository versions,
                          SpeakingProperties properties, ObjectMapper mapper, AdminAuditRepository audits) {
        this.scenarios = scenarios;
        this.versions = versions;
        this.properties = properties;
        this.mapper = mapper;
        this.audits = audits;
        this.topics = new TopicOwnerClient(properties.topicsBaseUrl(), properties.topicsToken());
    }

    public List<Map<String, Object>> published(String level) {
        requireCatalog();
        return scenarios.findByStatusOrderByTitleAsc("PUBLISHED").stream()
                .map(item -> versions.findByScenarioIdAndVersionNo(item.getId(), item.getPublishedVersion()).orElse(null))
                .filter(java.util.Objects::nonNull)
                .filter(item -> level == null || level.isBlank() || item.getLevel().equalsIgnoreCase(level))
                .map(this::learnerView).toList();
    }

    public Map<String, Object> publishedOne(UUID id) {
        requireCatalog();
        return learnerView(requirePublished(id));
    }

    public List<Map<String, Object>> adminList() {
        return scenarios.findAll().stream().map(this::adminView).toList();
    }

    @Transactional
    public Map<String, Object> saveDraft(String actor, UUID id, Draft draft) {
        validate(draft);
        if (draft.topicIds() != null && !draft.topicIds().isEmpty()) topics.validate(draft.topicIds());
        Instant now = Instant.now();
        ScenarioEntity entity = id == null ? new ScenarioEntity() : scenarios.findById(id)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        if (entity.getId() == null) {
            entity.setId(UUID.randomUUID());
            entity.setCreatedAt(now);
            entity.setSlug(slug(draft.title()));
        }
        if ("ARCHIVED".equals(entity.getStatus()) || "PUBLISHED".equals(entity.getStatus())) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        entity.setStatus(entity.getStatus() == null ? "DRAFT" : entity.getStatus());
        apply(entity, draft, now);
        ScenarioEntity saved = scenarios.save(entity);
        audit(actor, id == null ? "SCENARIO_CREATE" : "SCENARIO_UPDATE", saved.getId().toString());
        return adminView(saved);
    }

    @Transactional
    public Map<String, Object> publish(String actor, UUID id) {
        ScenarioEntity entity = scenarios.findById(id).orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        validate(new Draft(entity.getTitle(), entity.getSummary(), entity.getLevel(), entity.getLearnerRole(),
                entity.getPartnerRole(), entity.getBackground(), entity.getOpening(), readGoals(entity.getGoalsJson()), List.of()));
        int next = entity.getPublishedVersion() == null ? 1 : entity.getPublishedVersion() + 1;
        ScenarioVersionEntity version = new ScenarioVersionEntity();
        version.setScenarioId(entity.getId());
        version.setVersionNo(next);
        version.setLevel(entity.getLevel());
        version.setTitle(entity.getTitle());
        version.setSummary(entity.getSummary());
        version.setLearnerRole(entity.getLearnerRole());
        version.setPartnerRole(entity.getPartnerRole());
        version.setBackground(entity.getBackground());
        version.setOpening(entity.getOpening());
        version.setGoalsJson(entity.getGoalsJson());
        version.setTopicIdsJson(entity.getTopicIdsJson());
        version.setPromptVersion(properties.promptVersion());
        version.setPublishedAt(Instant.now());
        versions.save(version);
        entity.setPublishedVersion(next);
        entity.setStatus("PUBLISHED");
        entity.setUpdatedAt(Instant.now());
        audit(actor, "SCENARIO_PUBLISH", entity.getId().toString());
        return adminView(scenarios.save(entity));
    }

    @Transactional
    public Map<String, Object> clonePublished(String actor, UUID id) {
        ScenarioEntity source = scenarios.findById(id).orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        ScenarioVersionEntity version = versions.findByScenarioIdAndVersionNo(id, source.getPublishedVersion() == null ? 0 : source.getPublishedVersion())
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        Draft draft = new Draft(version.getTitle() + " copy", version.getSummary(), version.getLevel(), version.getLearnerRole(),
                version.getPartnerRole(), version.getBackground(), version.getOpening(), readGoals(version.getGoalsJson()), List.of());
        return saveDraft(actor, null, draft);
    }

    public Map<String, Object> archive(String actor, UUID id) {
        ScenarioEntity entity = scenarios.findById(id).orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        entity.setStatus("ARCHIVED");
        entity.setUpdatedAt(Instant.now());
        audit(actor, "SCENARIO_ARCHIVE", entity.getId().toString());
        return adminView(scenarios.save(entity));
    }

    private void audit(String actor, String action, String target) {
        AdminAuditEntity row = new AdminAuditEntity();
        row.setId(UUID.randomUUID());
        row.setActorId(actor);
        row.setAction(action);
        row.setTargetId(target);
        row.setDetail("no-secret");
        row.setCreatedAt(Instant.now());
        audits.save(row);
    }

    public ScenarioVersionEntity requirePublished(UUID id) {
        ScenarioEntity entity = scenarios.findById(id).filter(row -> "PUBLISHED".equals(row.getStatus()) && row.getPublishedVersion() != null)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        return versions.findByScenarioIdAndVersionNo(id, entity.getPublishedVersion())
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
    }

    private void requireCatalog() {
        if (!properties.catalogEnabled()) throw new AppException(SpeakingErrorCode.FEATURE_DISABLED);
    }

    private void validate(Draft draft) {
        if (draft.title() == null || draft.title().isBlank() || draft.title().length() > 160
                || draft.opening() == null || draft.opening().isBlank()
                || draft.goals() == null || draft.goals().isEmpty() || draft.goals().size() > 5
                || !LEVELS.contains(draft.level())) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
    }

    private void apply(ScenarioEntity entity, Draft draft, Instant now) {
        entity.setTitle(draft.title().strip());
        entity.setSummary(limit(draft.summary(), 500));
        entity.setLevel(draft.level());
        entity.setLearnerRole(limit(draft.learnerRole(), 160));
        entity.setPartnerRole(limit(draft.partnerRole(), 160));
        entity.setBackground(limit(draft.background(), 2000));
        entity.setOpening(limit(draft.opening(), 1000));
        entity.setGoalsJson(write(draft.goals()));
        entity.setTopicIdsJson(write(draft.topicIds() == null ? List.of() : draft.topicIds()));
        entity.setUpdatedAt(now);
    }

    private Map<String, Object> learnerView(ScenarioVersionEntity item) {
        Map<String, Object> body = new java.util.LinkedHashMap<>();
        body.put("id", item.getScenarioId().toString());
        body.put("title", item.getTitle());
        body.put("summary", item.getSummary());
        body.put("level", item.getLevel());
        body.put("learnerRole", item.getLearnerRole());
        body.put("partnerRole", item.getPartnerRole());
        body.put("background", item.getBackground());
        body.put("goals", readGoals(item.getGoalsJson()));
        body.put("version", item.getVersionNo());
        body.put("durations", List.of(300, 600, 900));
        return body;
    }

    private Map<String, Object> adminView(ScenarioEntity item) {
        Map<String, Object> body = new java.util.LinkedHashMap<>();
        body.put("id", item.getId().toString());
        body.put("slug", item.getSlug());
        body.put("status", item.getStatus());
        body.put("title", item.getTitle());
        body.put("summary", item.getSummary());
        body.put("level", item.getLevel());
        body.put("learnerRole", item.getLearnerRole());
        body.put("partnerRole", item.getPartnerRole());
        body.put("background", item.getBackground());
        body.put("opening", item.getOpening());
        body.put("goals", readGoals(item.getGoalsJson()));
        body.put("topicIds", readGoals(item.getTopicIdsJson()));
        body.put("publishedVersion", item.getPublishedVersion());
        return body;
    }

    private List<String> readGoals(String json) {
        try { return mapper.readValue(json, new TypeReference<>() {}); }
        catch (Exception ex) { return List.of(); }
    }

    private String write(Object value) {
        try { return mapper.writeValueAsString(value); }
        catch (Exception ex) { throw new AppException(SpeakingErrorCode.REQUEST_INVALID); }
    }

    private static String limit(String value, int max) {
        String clean = value == null ? "" : value.strip();
        if (clean.length() > max) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        return clean;
    }

    private static String slug(String title) {
        String base = title.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
        if (base.isBlank()) base = "scenario";
        return (base + "-" + UUID.randomUUID().toString().substring(0, 8)).substring(0, Math.min(80, base.length() + 9));
    }

    public record Draft(String title, String summary, String level, String learnerRole, String partnerRole,
                        String background, String opening, List<String> goals, List<Long> topicIds) {}
}
