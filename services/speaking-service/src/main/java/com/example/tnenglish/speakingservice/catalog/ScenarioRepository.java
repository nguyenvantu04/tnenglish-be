package com.example.tnenglish.speakingservice.catalog;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ScenarioRepository extends JpaRepository<ScenarioEntity, UUID> {
    List<ScenarioEntity> findByStatusOrderByTitleAsc(String status);
    Optional<ScenarioEntity> findBySlug(String slug);
    long countByStatus(String status);

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @org.springframework.data.jpa.repository.Query("select s from ScenarioEntity s where s.id = :id")
    Optional<ScenarioEntity> lockById(@org.springframework.data.repository.query.Param("id") UUID id);
}
