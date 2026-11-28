package com.example.tnenglish.dictationworker.operations;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface DictationSettingsAuditRepository extends JpaRepository<DictationSettingsAuditEntity, UUID> {
}
