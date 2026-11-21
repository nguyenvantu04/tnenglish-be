package com.example.tnenglish.topics;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "topic_audit")
public class TopicAudit {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "topic_id", nullable = false) private long topicId;
    @Column(length = 200, nullable = false) private String actor;
    @Column(length = 30, nullable = false) private String action;
    @Column(name = "topic_version", nullable = false) private long topicVersion;
    @Column(name = "created_at", nullable = false) private Instant createdAt;
    protected TopicAudit() {}
    public TopicAudit(long topicId, String actor, String action, long topicVersion, Instant createdAt) {
        this.topicId = topicId; this.actor = actor; this.action = action;
        this.topicVersion = topicVersion; this.createdAt = createdAt;
    }
}
