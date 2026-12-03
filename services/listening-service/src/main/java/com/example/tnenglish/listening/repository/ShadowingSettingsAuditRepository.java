package com.example.tnenglish.listening.repository;

import com.example.tnenglish.listening.entity.ShadowingSettingsAuditEntity;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface ShadowingSettingsAuditRepository extends JpaRepository<ShadowingSettingsAuditEntity, UUID> {
}
