package com.example.tnenglish.speakingservice.operations;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface AdminAuditRepository extends JpaRepository<AdminAuditEntity, UUID> {
}
