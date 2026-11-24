package com.example.tnenglish.speakingservice.operations;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_admin_audit")
public class AdminAuditEntity {
    @Id
    private UUID id;
    @Column(name = "actor_id", nullable = false, length = 64)
    private String actorId;
    @Column(nullable = false, length = 60)
    private String action;
    @Column(name = "target_id", length = 64)
    private String targetId;
    @Column(length = 300)
    private String detail;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public void setId(UUID id) { this.id = id; }
    public void setActorId(String actorId) { this.actorId = actorId; }
    public void setAction(String action) { this.action = action; }
    public void setTargetId(String targetId) { this.targetId = targetId; }
    public void setDetail(String detail) { this.detail = detail; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
