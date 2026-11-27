package com.example.tnenglish.speakingservice.catalog;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.common.topics.TopicOwnerClient;
import com.example.tnenglish.speakingservice.SpeakingErrorCode;
import com.example.tnenglish.speakingservice.SpeakingProperties;
import com.example.tnenglish.speakingservice.operations.AdminAuditRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class CatalogServiceTest {
    private final Map<UUID, ScenarioEntity> scenarioStore = new LinkedHashMap<>();
    private final List<ScenarioVersionEntity> versionStore = new ArrayList<>();
    private CatalogService catalog;

    @BeforeEach
    void setUp() {
        ScenarioRepository scenarios = mock(ScenarioRepository.class);
        ScenarioVersionRepository versions = mock(ScenarioVersionRepository.class);
        AdminAuditRepository audits = mock(AdminAuditRepository.class);
        TopicOwnerClient topics = mock(TopicOwnerClient.class);
        SpeakingProperties properties = new SpeakingProperties();
        properties.setCatalogEnabled(true);

        when(scenarios.save(any(ScenarioEntity.class))).thenAnswer(inv -> {
            ScenarioEntity entity = inv.getArgument(0);
            scenarioStore.put(entity.getId(), entity);
            return entity;
        });
        when(scenarios.findById(any(UUID.class))).thenAnswer(inv -> Optional.ofNullable(scenarioStore.get(inv.getArgument(0))));
        when(scenarios.lockById(any(UUID.class))).thenAnswer(inv -> Optional.ofNullable(scenarioStore.get(inv.getArgument(0))));
        when(scenarios.existsById(any(UUID.class))).thenAnswer(inv -> scenarioStore.containsKey(inv.getArgument(0)));
        when(scenarios.findByStatusOrderByTitleAsc(any())).thenAnswer(inv -> {
            String status = inv.getArgument(0);
            return scenarioStore.values().stream().filter(item -> status.equals(item.getStatus())).toList();
        });
        when(versions.saveAndFlush(any(ScenarioVersionEntity.class))).thenAnswer(inv -> {
            ScenarioVersionEntity v = inv.getArgument(0);
            versionStore.add(v);
            return v;
        });
        when(versions.findByScenarioIdAndVersionNo(any(UUID.class), anyInt())).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            int no = inv.getArgument(1);
            return versionStore.stream().filter(v -> id.equals(v.getScenarioId()) && v.getVersionNo() == no).findFirst();
        });
        when(versions.findByScenarioIdOrderByVersionNoDesc(any(UUID.class))).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            return versionStore.stream().filter(v -> id.equals(v.getScenarioId()))
                    .sorted(Comparator.comparingInt(ScenarioVersionEntity::getVersionNo).reversed()).toList();
        });
        catalog = new CatalogService(scenarios, versions, properties, new ObjectMapper(), audits, topics);
    }

    private ScenarioContent sampleContent(String criteria) {
        return new ScenarioContent("Order a drink politely.", 5,
                List.of(new ScenarioContent.Objective("order", "Order a drink", criteria, true)),
                List.of("latte"), List.of("Could I get a latte, please?"),
                List.of("Stay in cafe role"), "Private rubric note");
    }

    @Test
    void draftSavePublishImmutabilityLearnerRedactionAndRollbackToDraftWorkEndToEnd() {
        var created = catalog.saveDraft("admin-1", null, new CatalogService.Draft(
                "Ordering v1", "Cafe roleplay", "A2", "Customer", "Barista",
                "Morning cafe", "Hello! What can I get you?", List.of(), List.of(1L),
                null, sampleContent("Learner states drink clearly")));
        UUID id = UUID.fromString((String) created.get("id"));
        assertEquals("DRAFT", created.get("status"));
        assertTrue(catalog.published("").isEmpty());

        var publishedV1 = catalog.publish("admin-1", id, 1);
        assertEquals("PUBLISHED", publishedV1.get("status"));
        assertEquals(1, publishedV1.get("publishedVersion"));
        assertFalse((Boolean) publishedV1.get("hasUnpublishedChanges"));

        var learnerV1 = catalog.publishedOne(id);
        assertEquals("Ordering v1", learnerV1.get("title"));
        assertFalse(learnerV1.toString().contains("Private rubric note"));
        assertFalse(learnerV1.toString().contains("Learner states drink clearly"));

        var editedDraft = catalog.saveDraft("admin-1", id, new CatalogService.Draft(
                "Ordering v2", "Updated cafe roleplay", "B1", "Customer", "Barista",
                "Busy cafe", "Hi there!", List.of(), List.of(1L),
                1, sampleContent("Learner states drink and size")));
        assertEquals(2, editedDraft.get("draftRevision"));
        assertTrue((Boolean) editedDraft.get("hasUnpublishedChanges"));
        // Active learners still read immutable v1 while draft v2 is unpublished.
        assertEquals("Ordering v1", catalog.publishedOne(id).get("title"));

        var publishedV2 = catalog.publish("admin-1", id, 2);
        assertEquals(2, publishedV2.get("publishedVersion"));
        assertEquals("Ordering v2", catalog.publishedOne(id).get("title"));

        var restored = catalog.restoreDraft("admin-1", id, 1, 2);
        assertEquals("Ordering v1", restored.get("title"));
        assertEquals(3, restored.get("draftRevision"));
        assertEquals(2, restored.get("publishedVersion"));
        assertTrue((Boolean) restored.get("hasUnpublishedChanges"));
        assertEquals(2, catalog.versions(id).size());
    }

    @Test
    void staleRevisionThrowsConflictAndIncompleteDraftBlocksPublish() {
        var created = catalog.saveDraft("admin-1", null, new CatalogService.Draft(
                "Incomplete draft", "Summary", "A1", "Customer", "Clerk",
                "Shop", "Hello!", List.of(), List.of(),
                null, sampleContent("")));
        UUID id = UUID.fromString((String) created.get("id"));

        AppException stale = assertThrows(AppException.class, () -> catalog.saveDraft("admin-1", id,
                new CatalogService.Draft("Changed", "Summary", "A1", "Customer", "Clerk",
                        "Shop", "Hello!", List.of(), List.of(), 99, sampleContent("ok"))));
        assertEquals(SpeakingErrorCode.REVISION_CONFLICT, stale.getErrorCode());

        AppException invalidPublish = assertThrows(AppException.class, () -> catalog.publish("admin-1", id, 1));
        assertEquals(SpeakingErrorCode.REQUEST_INVALID, invalidPublish.getErrorCode());
    }

    @Test
    void unpublishHidesScenarioFromLearnersWhilePreservingVersionHistoryAndCloneCreatesDraft() {
        var created = catalog.saveDraft("admin-1", null, new CatalogService.Draft(
                "Hotel check-in", "Summary", "B1", "Guest", "Receptionist",
                "Lobby", "Welcome!", List.of(), List.of(2L),
                null, sampleContent("States reservation name")));
        UUID id = UUID.fromString((String) created.get("id"));
        catalog.publish("admin-1", id, 1);

        var cloned = catalog.clonePublished("admin-1", id);
        assertEquals("DRAFT", cloned.get("status"));
        assertNull(cloned.get("publishedVersion"));
        assertTrue(((String) cloned.get("title")).endsWith(" copy"));

        var unpublished = catalog.unpublish("admin-1", id, 1);
        assertEquals("DRAFT", unpublished.get("status"));
        assertThrows(AppException.class, () -> catalog.requirePublished(id));
        assertEquals(1, catalog.versions(id).size());
    }
}
