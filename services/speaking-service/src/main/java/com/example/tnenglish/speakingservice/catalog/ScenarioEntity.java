package com.example.tnenglish.speakingservice.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_scenarios")
public class ScenarioEntity {
    @Id
    private UUID id;
    @Column(nullable = false, length = 80)
    private String slug;
    @Column(nullable = false, length = 20)
    private String status;
    @Column(nullable = false, length = 8)
    private String level;
    @Column(name = "lesson_mode", nullable = false, length = 20)
    private String lessonMode = "ROLEPLAY";
    @Column(nullable = false, length = 160)
    private String title;
    @Column(nullable = false, length = 500)
    private String summary;
    @Column(name = "learner_role", nullable = false, length = 160)
    private String learnerRole;
    @Column(name = "partner_role", nullable = false, length = 160)
    private String partnerRole;
    @Column(nullable = false, length = 2000)
    private String background;
    @Column(nullable = false, length = 1000)
    private String opening;
    @Column(name = "goals_json", nullable = false, columnDefinition = "nvarchar(max)")
    private String goalsJson;
    @Column(name = "topic_ids_json", nullable = false, length = 500)
    private String topicIdsJson;
    @Column(name = "published_version")
    private Integer publishedVersion;
    @Column(name = "draft_revision", nullable = false)
    private int draftRevision = 1;
    @Column(name = "published_revision")
    private Integer publishedRevision;
    @Column(name = "content_json", nullable = false, columnDefinition = "nvarchar(max)")
    private String contentJson = "{}";
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public UUID getId() { return id; }
    public String getSlug() { return slug; }
    public String getStatus() { return status; }
    public String getLevel() { return level; }
    public String getLessonMode() { return lessonMode; }
    public void setLessonMode(String value) { lessonMode = value == null || value.isBlank() ? "ROLEPLAY" : value; }
    public String getTitle() { return title; }
    public String getSummary() { return summary; }
    public String getLearnerRole() { return learnerRole; }
    public String getPartnerRole() { return partnerRole; }
    public String getBackground() { return background; }
    public String getOpening() { return opening; }
    public String getGoalsJson() { return goalsJson; }
    public String getTopicIdsJson() { return topicIdsJson; }
    public Integer getPublishedVersion() { return publishedVersion; }
    public int getDraftRevision() { return draftRevision; }
    public Integer getPublishedRevision() { return publishedRevision; }
    public String getContentJson() { return contentJson; }
    public void setDraftRevision(int value) { draftRevision = value; }
    public void setPublishedRevision(Integer value) { publishedRevision = value; }
    public void setContentJson(String value) { contentJson = value; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }

    public void setId(UUID id) { this.id = id; }
    public void setSlug(String slug) { this.slug = slug; }
    public void setStatus(String status) { this.status = status; }
    public void setLevel(String level) { this.level = level; }
    public void setTitle(String title) { this.title = title; }
    public void setSummary(String summary) { this.summary = summary; }
    public void setLearnerRole(String learnerRole) { this.learnerRole = learnerRole; }
    public void setPartnerRole(String partnerRole) { this.partnerRole = partnerRole; }
    public void setBackground(String background) { this.background = background; }
    public void setOpening(String opening) { this.opening = opening; }
    public void setGoalsJson(String goalsJson) { this.goalsJson = goalsJson; }
    public void setTopicIdsJson(String topicIdsJson) { this.topicIdsJson = topicIdsJson; }
    public void setPublishedVersion(Integer publishedVersion) { this.publishedVersion = publishedVersion; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
