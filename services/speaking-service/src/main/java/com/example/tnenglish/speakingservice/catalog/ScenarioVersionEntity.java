package com.example.tnenglish.speakingservice.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_scenario_versions")
@IdClass(ScenarioVersionEntity.Key.class)
public class ScenarioVersionEntity {
    @Id
    @Column(name = "scenario_id")
    private UUID scenarioId;
    @Id
    @Column(name = "version_no")
    private int versionNo;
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
    @Column(name = "prompt_version", nullable = false, length = 40)
    private String promptVersion;
    @Column(name = "content_json", nullable = false, columnDefinition = "nvarchar(max)")
    private String contentJson = "{}";
    @Column(name = "published_at", nullable = false)
    private Instant publishedAt;

    public UUID getScenarioId() { return scenarioId; }
    public int getVersionNo() { return versionNo; }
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
    public String getPromptVersion() { return promptVersion; }
    public String getContentJson() { return contentJson; }
    public Instant getPublishedAt() { return publishedAt; }
    public void setContentJson(String value) { contentJson = value; }
    public void setScenarioId(UUID scenarioId) { this.scenarioId = scenarioId; }
    public void setVersionNo(int versionNo) { this.versionNo = versionNo; }
    public void setLevel(String level) { this.level = level; }
    public void setTitle(String title) { this.title = title; }
    public void setSummary(String summary) { this.summary = summary; }
    public void setLearnerRole(String learnerRole) { this.learnerRole = learnerRole; }
    public void setPartnerRole(String partnerRole) { this.partnerRole = partnerRole; }
    public void setBackground(String background) { this.background = background; }
    public void setOpening(String opening) { this.opening = opening; }
    public void setGoalsJson(String goalsJson) { this.goalsJson = goalsJson; }
    public void setTopicIdsJson(String topicIdsJson) { this.topicIdsJson = topicIdsJson; }
    public void setPromptVersion(String promptVersion) { this.promptVersion = promptVersion; }
    public void setPublishedAt(Instant publishedAt) { this.publishedAt = publishedAt; }

    public static class Key implements Serializable {
        private UUID scenarioId;
        private int versionNo;
        public Key() {}
        public Key(UUID scenarioId, int versionNo) { this.scenarioId = scenarioId; this.versionNo = versionNo; }
        @Override public boolean equals(Object other) {
            return other instanceof Key key && scenarioId.equals(key.scenarioId) && versionNo == key.versionNo;
        }
        @Override public int hashCode() { return scenarioId.hashCode() * 31 + versionNo; }
    }
}
