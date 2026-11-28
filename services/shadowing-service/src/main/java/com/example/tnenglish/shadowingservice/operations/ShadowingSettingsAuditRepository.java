package com.example.tnenglish.shadowingservice.operations;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface ShadowingSettingsAuditRepository extends JpaRepository<ShadowingSettingsAuditEntity, UUID> {
}
