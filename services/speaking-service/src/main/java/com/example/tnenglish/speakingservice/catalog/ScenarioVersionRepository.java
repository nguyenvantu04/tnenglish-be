package com.example.tnenglish.speakingservice.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ScenarioVersionRepository extends JpaRepository<ScenarioVersionEntity, ScenarioVersionEntity.Key> {
    @org.springframework.data.jpa.repository.Query("select v from ScenarioVersionEntity v, ScenarioEntity s where s.id=v.scenarioId and s.publishedVersion=v.versionNo and s.status='PUBLISHED' and s.id in :ids")
    List<ScenarioVersionEntity> findPublishedByScenarioIds(@org.springframework.data.repository.query.Param("ids") List<UUID> ids);

    Optional<ScenarioVersionEntity> findByScenarioIdAndVersionNo(UUID scenarioId, int versionNo);
    List<ScenarioVersionEntity> findByScenarioIdOrderByVersionNoDesc(UUID scenarioId);
}
