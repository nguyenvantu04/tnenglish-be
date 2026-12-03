package com.example.tnenglish.listening.entity;

import com.example.tnenglish.common.topics.TopicSnapshot;
import jakarta.persistence.*;

@Entity
@Table(name = "module_topics", schema = "dictation")
public class DictationTopicEntity {
    @Id private Long id;
    @Column(nullable = false, length = 100) private String name;
    @Column(name = "name_en", length = 100) private String nameEn;
    @Column(nullable = false, length = 100) private String slug;
    @Column(length = 500) private String description;
    @Column(name = "is_active", nullable = false) private boolean active;
    @Column(name = "topic_version", nullable = false) private long topicVersion;
    public Long getId() { return id; }
    public boolean isActive() { return active; }
    public String getName() { return name; }
    public String getSlug() { return slug; }
    public void apply(TopicSnapshot.Topic t) {
        id = t.id(); name = t.name(); nameEn = t.nameEn(); slug = t.slug();
        description = t.description(); active = t.active(); topicVersion = t.version();
    }
}
