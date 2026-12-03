package com.example.tnenglish.speakingservice.catalog;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.common.topics.TopicOwnerClient;
import com.example.tnenglish.common.topics.TopicSnapshot;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.operations.AdminAuditEntity;
import com.example.tnenglish.speakingservice.operations.AdminAuditRepository;
import com.example.tnenglish.speakingservice.operations.RuntimeSettingsService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;

@Service
public class CatalogService {
    private static final Set<String> LEVELS = Set.of("A1", "A2", "B1", "B2", "C1", "C2");
    private static final Set<String> LESSON_MODES = Set.of("ROLEPLAY", "TOPIC");
    private final ScenarioRepository scenarios;
    private final ScenarioVersionRepository versions;
    private final SpeakingProperties properties;
    private final RuntimeSettingsService settings;
    private final ObjectMapper mapper;
    private final TopicOwnerClient topics;
    private com.example.tnenglish.common.topics.ModuleTopicStore localTopics;
    private final AdminAuditRepository audits;
    private org.springframework.jdbc.core.JdbcTemplate jdbc;

    @org.springframework.beans.factory.annotation.Autowired
    public CatalogService(ScenarioRepository scenarios, ScenarioVersionRepository versions,
                          SpeakingProperties properties, RuntimeSettingsService settings,
                          ObjectMapper mapper, AdminAuditRepository audits, org.springframework.jdbc.core.JdbcTemplate jdbc,
                          com.example.tnenglish.speakingservice.topics.SpeakingModuleTopics localTopics) {
        this(scenarios, versions, properties, settings, mapper, audits,
                new TopicOwnerClient(properties.topicsBaseUrl(), properties.topicsToken()));
        this.jdbc = jdbc;
        this.localTopics = localTopics.store();
    }

    CatalogService(ScenarioRepository scenarios, ScenarioVersionRepository versions,
                   SpeakingProperties properties, ObjectMapper mapper, AdminAuditRepository audits,
                   TopicOwnerClient topics) {
        this(scenarios, versions, properties, null, mapper, audits, topics);
    }

    CatalogService(ScenarioRepository scenarios, ScenarioVersionRepository versions,
                   SpeakingProperties properties, RuntimeSettingsService settings,
                   ObjectMapper mapper, AdminAuditRepository audits, TopicOwnerClient topics) {
        this.scenarios = scenarios;
        this.versions = versions;
        this.properties = properties;
        this.settings = settings;
        this.mapper = mapper;
        this.audits = audits;
        this.topics = topics;
    }

    public List<TopicSnapshot.Topic> categories() {
        requireCatalog();
        return (localTopics == null ? topics.snapshot().topics() : localTopics.all())
                .stream().filter(TopicSnapshot.Topic::active).toList();
    }

    private void validateTopics(List<Long> ids) {
        if (localTopics != null) localTopics.validate(ids);
        else topics.validate(ids);
    }

    public List<Map<String, Object>> published(String level) {
        return published(level, null, null, null);
    }

    public List<Map<String, Object>> published(String level, Long topicId, String lessonMode, String q) {
        requireCatalog();
        String query = q == null ? "" : q.strip().toLowerCase(Locale.ROOT);
        boolean topicEnabled = settings != null && settings.topicSpeakingEnabled();
        var published=scenarios.findByStatusOrderByTitleAsc("PUBLISHED");
        Map<UUID,ScenarioVersionEntity> current=new java.util.HashMap<>();
        for(int from=0;from<published.size();from+=500){
            var ids=published.subList(from,Math.min(from+500,published.size())).stream().map(ScenarioEntity::getId).toList();
            versions.findPublishedByScenarioIds(ids).forEach(v->current.put(v.getScenarioId(),v));
        }
        return published.stream().map(item->current.get(item.getId()))
                .filter(Objects::nonNull)
                .filter(item -> topicEnabled || !"TOPIC".equalsIgnoreCase(item.getLessonMode()))
                .filter(item -> level == null || level.isBlank() || item.getLevel().equalsIgnoreCase(level))
                .filter(item -> lessonMode == null || lessonMode.isBlank() || item.getLessonMode().equalsIgnoreCase(lessonMode))
                .filter(item -> topicId == null || ScenarioContent.topicIds(mapper, item.getTopicIdsJson()).contains(topicId))
                .filter(item -> query.isEmpty() || matchesSearch(item.getTitle(), item.getSummary(), query))
                .map(this::learnerView).toList();
    }

    public Map<String, Object> publishedPage(String level, Long topicId, String lessonMode, String q, int page, int size) {
        requireCatalog();
        return databasePage(true, null, level, topicId, lessonMode, q, page, size);
    }

    public Map<String, Object> publishedOne(UUID id) {
        requireCatalog();
        return learnerView(requirePublished(id));
    }

    public List<Map<String, Object>> adminList() {
        return adminFiltered(null, null, null, null, null);
    }

    public List<Map<String, Object>> adminFiltered(String status, String level, Long topicId, String lessonMode, String q) {
        String query = q == null ? "" : q.strip().toLowerCase(Locale.ROOT);
        return scenarios.findAll().stream()
                .sorted(Comparator.comparing(ScenarioEntity::getUpdatedAt).reversed())
                .filter(item -> status == null || status.isBlank() || item.getStatus().equalsIgnoreCase(status))
                .filter(item -> level == null || level.isBlank() || item.getLevel().equalsIgnoreCase(level))
                .filter(item -> lessonMode == null || lessonMode.isBlank() || item.getLessonMode().equalsIgnoreCase(lessonMode))
                .filter(item -> topicId == null || ScenarioContent.topicIds(mapper, item.getTopicIdsJson()).contains(topicId))
                .filter(item -> query.isEmpty() || matchesSearch(item.getTitle(), item.getSummary(), query))
                .map(this::adminView).toList();
    }

    public Map<String, Object> adminPage(String status, String level, Long topicId, String lessonMode, String q, int page, int size) {
        return databasePage(false, status, level, topicId, lessonMode, q, page, size);
    }

    public Map<String, Object> adminOne(UUID id) {
        return adminView(scenarios.findById(id).orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND)));
    }

    @Transactional
    public Map<String, Object> saveDraft(String actor, UUID id, Draft draft) {
        validateDraft(draft);
        List<Long> ids = checkedTopics(draft.topicIds());
        Instant now = Instant.now();
        ScenarioEntity entity = id == null ? new ScenarioEntity() : locked(id, draft.expectedRevision());
        List<Long> existing = id == null ? List.of() : ScenarioContent.topicIds(mapper, entity.getTopicIdsJson());
        validateTopics(ids.stream().filter(topicId -> !existing.contains(topicId)).toList());
        if ("ARCHIVED".equals(entity.getStatus())) throw new AppException(SpeakingErrorCode.CONFLICT);
        if (entity.getPublishedVersion() != null && !entity.getLessonMode().equals(draft.resolvedLessonMode())) {
            throw new AppException(SpeakingErrorCode.CONFLICT);
        }
        if (id == null) {
            entity.setId(UUID.randomUUID());
            entity.setCreatedAt(now);
            entity.setSlug(slug(draft.title()));
            entity.setStatus("DRAFT");
        } else {
            entity.setDraftRevision(entity.getDraftRevision() + 1);
        }
        entity.setTitle(ScenarioContent.text(draft.title(), 120));
        entity.setSummary(ScenarioContent.text(draft.summary(), 500));
        entity.setLevel(draft.level());
        entity.setLessonMode(draft.resolvedLessonMode());
        entity.setLearnerRole(ScenarioContent.text(draft.learnerRole(), 160));
        entity.setPartnerRole(ScenarioContent.text(draft.partnerRole(), 160));
        entity.setBackground(ScenarioContent.text(draft.background(), 2000));
        entity.setOpening(ScenarioContent.text(draft.opening(), 1000));
        ScenarioContent content = draft.content() == null ? ScenarioContent.empty() : draft.content();
        List<String> labels = content.objectives().isEmpty()
                ? (draft.goals() == null ? List.of() : draft.goals())
                : content.objectives().stream().map(ScenarioContent.Objective::title).toList();
        entity.setGoalsJson(write(labels));
        entity.setContentJson(write(content));
        entity.setTopicIdsJson(write(ids));
        entity.setUpdatedAt(now);
        audit(actor, id == null ? "SCENARIO_CREATE" : "SCENARIO_DRAFT_UPDATE", entity.getId().toString());
        return adminView(scenarios.save(entity));
    }

    @Transactional
    public Map<String, Object> publish(String actor, UUID id, Integer expectedRevision) {
        ScenarioEntity entity = locked(id, expectedRevision);
        if ("ARCHIVED".equals(entity.getStatus())) throw new AppException(SpeakingErrorCode.CONFLICT);
        if ("PUBLISHED".equals(entity.getStatus()) && Integer.valueOf(entity.getDraftRevision()).equals(entity.getPublishedRevision())) {
            return adminView(entity);
        }
        ScenarioContent content = ScenarioContent.read(mapper, entity.getContentJson());
        content.requirePublishable(entity.getLessonMode());
        if (entity.getTitle().isBlank() || entity.getTitle().length() > 120 || entity.getSummary().isBlank()
                || entity.getLearnerRole().isBlank() || entity.getPartnerRole().isBlank()
                || entity.getBackground().isBlank() || entity.getOpening().isBlank()) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        List<Long> ids = ScenarioContent.topicIds(mapper, entity.getTopicIdsJson());
        if (ids.isEmpty()) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        validateTopics(ids);
        int next = entity.getPublishedVersion() == null ? 1 : entity.getPublishedVersion() + 1;
        ScenarioVersionEntity version = new ScenarioVersionEntity();
        version.setScenarioId(id);
        version.setVersionNo(next);
        version.setLevel(entity.getLevel());
        version.setLessonMode(entity.getLessonMode());
        version.setTitle(entity.getTitle());
        version.setSummary(entity.getSummary());
        version.setLearnerRole(entity.getLearnerRole());
        version.setPartnerRole(entity.getPartnerRole());
        version.setBackground(entity.getBackground());
        version.setOpening(entity.getOpening());
        version.setGoalsJson(entity.getGoalsJson());
        version.setContentJson(entity.getContentJson());
        version.setTopicIdsJson(entity.getTopicIdsJson());
        version.setPromptVersion(properties.promptVersion());
        version.setPublishedAt(Instant.now());
        versions.saveAndFlush(version);
        entity.setPublishedVersion(next);
        entity.setPublishedRevision(entity.getDraftRevision());
        entity.setStatus("PUBLISHED");
        entity.setUpdatedAt(Instant.now());
        audit(actor, "SCENARIO_PUBLISH", id + ":v" + next);
        return adminView(scenarios.save(entity));
    }

    @Transactional
    public Map<String, Object> clonePublished(String actor, UUID id) {
        ScenarioVersionEntity version = requirePublishedForAdmin(id);
        String title = version.getTitle();
        title = title.substring(0, Math.min(title.length(), 110)) + " copy";
        return saveDraft(actor, null, new Draft(title, version.getSummary(), version.getLevel(),
                version.getLessonMode(), version.getLearnerRole(), version.getPartnerRole(),
                version.getBackground(), version.getOpening(),
                ScenarioContent.legacyGoals(mapper, version.getGoalsJson()),
                ScenarioContent.topicIds(mapper, version.getTopicIdsJson()),
                null, ScenarioContent.read(mapper, version.getContentJson())));
    }

    @Transactional
    public Map<String, Object> unpublish(String actor, UUID id, Integer revision) {
        ScenarioEntity entity = locked(id, revision);
        if (!"PUBLISHED".equals(entity.getStatus())) throw new AppException(SpeakingErrorCode.CONFLICT);
        // DRAFT means unavailable for new sessions; immutable versions and old sessions remain intact.
        entity.setStatus("DRAFT");
        entity.setDraftRevision(entity.getDraftRevision() + 1);
        entity.setUpdatedAt(Instant.now());
        audit(actor, "SCENARIO_UNPUBLISH", id.toString());
        return adminView(scenarios.save(entity));
    }

    @Transactional
    public Map<String, Object> archive(String actor, UUID id, Integer revision) {
        ScenarioEntity entity = locked(id, revision);
        entity.setStatus("ARCHIVED");
        entity.setDraftRevision(entity.getDraftRevision() + 1);
        entity.setUpdatedAt(Instant.now());
        audit(actor, "SCENARIO_ARCHIVE", id.toString());
        return adminView(scenarios.save(entity));
    }

    private ScenarioEntity locked(UUID id, Integer revision) {
        ScenarioEntity entity = scenarios.lockById(id).orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        if (revision == null || revision != entity.getDraftRevision()) throw new AppException(SpeakingErrorCode.REVISION_CONFLICT);
        return entity;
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

    public List<Map<String, Object>> versions(UUID id) {
        if (!scenarios.existsById(id)) throw new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND);
        return versions.findByScenarioIdOrderByVersionNoDesc(id).stream().map(version -> {
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("versionNo", version.getVersionNo());
            item.put("level", version.getLevel());
            item.put("lessonMode", version.getLessonMode());
            item.put("title", version.getTitle());
            item.put("summary", version.getSummary());
            item.put("promptVersion", version.getPromptVersion());
            item.put("publishedAt", version.getPublishedAt().toString());
            return item;
        }).toList();
    }

    @Transactional
    public Map<String, Object> restoreDraft(String actor, UUID id, int versionNo, Integer expectedRevision) {
        ScenarioEntity entity = locked(id, expectedRevision);
        if ("ARCHIVED".equals(entity.getStatus())) throw new AppException(SpeakingErrorCode.CONFLICT);
        ScenarioVersionEntity version = versions.findByScenarioIdAndVersionNo(id, versionNo)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        entity.setTitle(version.getTitle());
        entity.setSummary(version.getSummary());
        entity.setLevel(version.getLevel());
        entity.setLessonMode(version.getLessonMode());
        entity.setLearnerRole(version.getLearnerRole());
        entity.setPartnerRole(version.getPartnerRole());
        entity.setBackground(version.getBackground());
        entity.setOpening(version.getOpening());
        entity.setGoalsJson(version.getGoalsJson());
        entity.setContentJson(version.getContentJson());
        entity.setTopicIdsJson(version.getTopicIdsJson());
        entity.setDraftRevision(entity.getDraftRevision() + 1);
        entity.setUpdatedAt(Instant.now());
        audit(actor, "SCENARIO_RESTORE_DRAFT", id + ":v" + versionNo);
        return adminView(scenarios.save(entity));
    }

    @Transactional
    public ScenarioEntity requireSandboxDraft(String actor, UUID id) {
        ScenarioEntity entity = scenarios.findById(id).orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        if ("ARCHIVED".equals(entity.getStatus())) throw new AppException(SpeakingErrorCode.CONFLICT);
        ScenarioContent content = ScenarioContent.read(mapper, entity.getContentJson());
        content.requirePublishable(entity.getLessonMode());
        if (entity.getTitle().isBlank() || entity.getTitle().length() > 120 || entity.getSummary().isBlank()
                || entity.getLearnerRole().isBlank() || entity.getPartnerRole().isBlank()
                || entity.getBackground().isBlank() || entity.getOpening().isBlank()) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
        audit(actor, "SCENARIO_SANDBOX_TEST", id + ":r" + entity.getDraftRevision());
        return entity;
    }

    public ScenarioVersionEntity requirePublished(UUID id) {
        requireCatalog();
        ScenarioVersionEntity version = requirePublishedForAdmin(id);
        if ("TOPIC".equalsIgnoreCase(version.getLessonMode()) && (settings == null || !settings.topicSpeakingEnabled())) {
            throw new AppException(SpeakingErrorCode.FEATURE_DISABLED);
        }
        return version;
    }

    private ScenarioVersionEntity requirePublishedForAdmin(UUID id) {
        ScenarioEntity entity = scenarios.findById(id)
                .filter(row -> "PUBLISHED".equals(row.getStatus()) && row.getPublishedVersion() != null)
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
        return versions.findByScenarioIdAndVersionNo(id, entity.getPublishedVersion())
                .orElseThrow(() -> new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND));
    }

    private void requireCatalog() {
        boolean enabled = settings != null ? settings.catalogEnabled() : properties.catalogEnabled();
        if (!enabled) throw new AppException(SpeakingErrorCode.FEATURE_DISABLED);
    }

    private void validateDraft(Draft draft) {
        if (draft == null || draft.title() == null || draft.title().isBlank() || draft.title().length() > 120
                || draft.level() == null || !LEVELS.contains(draft.level())
                || !LESSON_MODES.contains(draft.resolvedLessonMode())
                || (draft.goals() != null && (draft.goals().size() > 10
                || draft.goals().stream().anyMatch(goal -> goal == null || goal.length() > 160)))) {
            throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        }
    }

    private List<Long> checkedTopics(List<Long> ids) {
        if (ids == null) return List.of();
        if (ids.size() > 20 || ids.stream().anyMatch(id -> id == null || id <= 0)
                || ids.stream().distinct().count() != ids.size()) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
        return List.copyOf(ids);
    }

    private Map<String, Object> learnerView(ScenarioVersionEntity item) {
        Map<String, Object> body = new LinkedHashMap<>();
        ScenarioContent content = ScenarioContent.read(mapper, item.getContentJson());
        body.put("id", item.getScenarioId().toString());
        body.put("title", item.getTitle());
        body.put("summary", item.getSummary());
        body.put("level", item.getLevel());
        body.put("lessonMode", item.getLessonMode());
        body.put("learnerRole", item.getLearnerRole());
        body.put("partnerRole", item.getPartnerRole());
        body.put("background", item.getBackground());
        body.put("goals", ScenarioContent.legacyGoals(mapper, item.getGoalsJson()));
        body.put("version", item.getVersionNo());
        body.put("durations", List.of(300, 600, 900));
        body.put("topicIds", ScenarioContent.topicIds(mapper, item.getTopicIdsJson()));
        body.put("learnerBrief", content.learnerBrief());
        body.put("estimatedMinutes", content.estimatedMinutes());
        body.put("objectives", content.objectives().stream().map(objective -> Map.of(
                "id", objective.id(), "title", objective.title(), "required", objective.required())).toList());
        body.put("questions", content.questions().stream().map(question -> Map.of(
                "id", question.id(), "prompt", question.prompt(), "targetSeconds", question.targetSeconds())).toList());
        body.put("vocabulary", content.vocabulary());
        body.put("samplePhrases", content.samplePhrases());
        return body;
    }

    private Map<String, Object> adminView(ScenarioEntity item) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("id", item.getId().toString());
        body.put("slug", item.getSlug());
        body.put("status", item.getStatus());
        body.put("title", item.getTitle());
        body.put("summary", item.getSummary());
        body.put("level", item.getLevel());
        body.put("lessonMode", item.getLessonMode());
        body.put("learnerRole", item.getLearnerRole());
        body.put("partnerRole", item.getPartnerRole());
        body.put("background", item.getBackground());
        body.put("opening", item.getOpening());
        body.put("goals", ScenarioContent.legacyGoals(mapper, item.getGoalsJson()));
        body.put("topicIds", ScenarioContent.topicIds(mapper, item.getTopicIdsJson()));
        body.put("content", ScenarioContent.read(mapper, item.getContentJson()));
        body.put("draftRevision", item.getDraftRevision());
        body.put("publishedVersion", item.getPublishedVersion());
        body.put("hasUnpublishedChanges", !Integer.valueOf(item.getDraftRevision()).equals(item.getPublishedRevision()));
        return body;
    }

    private static boolean matchesSearch(String title, String summary, String q) {
        return (title != null && title.toLowerCase(Locale.ROOT).contains(q))
                || (summary != null && summary.toLowerCase(Locale.ROOT).contains(q));
    }

    private Map<String, Object> databasePage(boolean published, String status, String level, Long topicId,
                                              String lessonMode, String q, int page, int size) {
        int safePage = Math.min(1_000_000, Math.max(0, page));
        int safeSize = Math.min(50, Math.max(1, size));
        String source = published ? "speaking_scenario_versions v JOIN speaking_scenarios s ON s.id=v.scenario_id AND s.published_version=v.version_no" : "speaking_scenarios v";
        String where = published ? "s.status='PUBLISHED'" : "1=1";
        var args = new java.util.ArrayList<Object>();
        if (published && (settings == null || !settings.topicSpeakingEnabled())) where += " AND v.lesson_mode='ROLEPLAY'";
        if (status != null && !status.isBlank() && !published) { where += " AND v.status=?"; args.add(status); }
        if (level != null && !level.isBlank()) { where += " AND v.level=?"; args.add(level); }
        if (lessonMode != null && !lessonMode.isBlank()) { where += " AND v.lesson_mode=?"; args.add(lessonMode); }
        if (topicId != null) {
            where += " AND EXISTS (SELECT 1 FROM OPENJSON(v.topic_ids_json) j WHERE TRY_CONVERT(bigint,j.value)=?)";
            args.add(topicId);
        }
        if (q != null && !q.isBlank()) {
            if (q.length() > 200) throw new AppException(SpeakingErrorCode.REQUEST_INVALID);
            where += " AND (CHARINDEX(?,v.title)>0 OR CHARINDEX(?,v.summary)>0)";
            args.add(q.strip()); args.add(q.strip());
        }
        Long total = jdbc.queryForObject("SELECT COUNT_BIG(*) FROM " + source + " WHERE " + where, Long.class, args.toArray());
        args.add((long) safePage * safeSize); args.add(safeSize);
        String idColumn = published ? "v.scenario_id" : "v.id";
        String order = published ? "v.title,v.scenario_id" : "v.updated_at DESC,v.id";
        var ids = jdbc.queryForList("SELECT CONVERT(varchar(36)," + idColumn + ") FROM " + source + " WHERE " + where
                + " ORDER BY " + order + " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY", String.class, args.toArray());
        var pageIds=ids.stream().map(UUID::fromString).toList();
        Map<UUID,Map<String,Object>> loaded=new java.util.HashMap<>();
        if(!pageIds.isEmpty()){
            if(published)versions.findPublishedByScenarioIds(pageIds).forEach(v->loaded.put(v.getScenarioId(),learnerView(v)));
            else scenarios.findAllById(pageIds).forEach(s->loaded.put(s.getId(),adminView(s)));
        }
        List<Map<String, Object>> items = pageIds.stream().map(id->{
            var item=loaded.get(id);
            if(item==null)throw new AppException(SpeakingErrorCode.SCENARIO_NOT_FOUND);
            return item;
        }).toList();
        return Map.of("page", safePage, "size", safeSize, "total", total == null ? 0L : total, "items", items);
    }

    private String write(Object value) {
        try { return mapper.writeValueAsString(value); }
        catch (Exception ex) { throw new AppException(SpeakingErrorCode.REQUEST_INVALID); }
    }

    private static String slug(String title) {
        String base = title.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
        if (base.isBlank()) base = "scenario";
        base = base.substring(0, Math.min(70, base.length()));
        return base + "-" + UUID.randomUUID().toString().substring(0, 8);
    }

    public record Draft(String title, String summary, String level, String lessonMode,
                        String learnerRole, String partnerRole, String background, String opening,
                        List<String> goals, List<Long> topicIds, Integer expectedRevision, ScenarioContent content) {
        public Draft(String title, String summary, String level, String learnerRole, String partnerRole,
                     String background, String opening, List<String> goals, List<Long> topicIds,
                     Integer expectedRevision, ScenarioContent content) {
            this(title, summary, level, "ROLEPLAY", learnerRole, partnerRole, background, opening,
                    goals, topicIds, expectedRevision, content);
        }

        public String resolvedLessonMode() {
            return lessonMode == null || lessonMode.isBlank() ? "ROLEPLAY" : lessonMode.strip().toUpperCase(Locale.ROOT);
        }
    }
}
