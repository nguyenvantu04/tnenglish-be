package com.example.tnenglish.listening.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "shadowing_settings_audit", schema = "shadowing")
public class ShadowingSettingsAuditEntity {

    @Id
    private UUID id;

    @Column(name = "actor_id", nullable = false, length = 64)
    private String actorId;

    @Column(name = "action", nullable = false, length = 60)
    private String action;

    @Column(name = "detail", length = 1000)
    private String detail;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public String getActorId() { return actorId; }
    public String getAction() { return action; }
    public String getDetail() { return detail; }
    public Instant getCreatedAt() { return createdAt; }

    public void setId(UUID id) { this.id = id; }
    public void setActorId(String actorId) { this.actorId = actorId; }
    public void setAction(String action) { this.action = action; }
    public void setDetail(String detail) { this.detail = detail; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
