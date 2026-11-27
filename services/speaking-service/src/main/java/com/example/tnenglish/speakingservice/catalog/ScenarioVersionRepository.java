package com.example.tnenglish.speakingservice.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ScenarioVersionRepository extends JpaRepository<ScenarioVersionEntity, ScenarioVersionEntity.Key> {
    Optional<ScenarioVersionEntity> findByScenarioIdAndVersionNo(UUID scenarioId, int versionNo);
    List<ScenarioVersionEntity> findByScenarioIdOrderByVersionNoDesc(UUID scenarioId);
}
