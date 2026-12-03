package com.example.tnenglish.topics;

import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity
@Table(name = "topics")
@Getter @Setter @Builder @NoArgsConstructor @AllArgsConstructor
public class TopicEntity {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(nullable = false, unique = true, length = 100) private String name;
    @Column(name = "name_en", length = 100) private String nameEn;
    @Column(nullable = false, unique = true, length = 100) private String slug;
    @Column(length = 500) private String description;
    @Column(name = "is_active", nullable = false) @Builder.Default private boolean active = true;
    @Version @Column(name = "topic_version", nullable = false) @Builder.Default private Long topicVersion = 0L;
    @Column(name = "created_at", nullable = false) @Builder.Default private Instant createdAt = Instant.now();
}
