package com.example.tnenglish.listening.repository;

import com.example.tnenglish.listening.entity.DictationSettingsAuditEntity;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface DictationSettingsAuditRepository extends JpaRepository<DictationSettingsAuditEntity, UUID> {
}
