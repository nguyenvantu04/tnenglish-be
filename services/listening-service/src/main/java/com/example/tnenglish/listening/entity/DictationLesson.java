package com.example.tnenglish.listening.entity;

import com.example.tnenglish.listening.enums.DictationStatus;
import com.example.tnenglish.listening.enums.Level;
import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "dictation_lessons", schema = "dictation")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class DictationLesson {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    @Column(nullable = false, length = 255)
    String title;

    @Column(length = 1000)
    String description;

    @Column(name = "youtube_url", length = 500)
    String youtubeUrl;

    @Column(name = "audio_url", length = 500)
    String audioUrl;

    @Column(name = "thumbnail_url", length = 500)
    String thumbnailUrl;

    /** Versioned content/media fingerprint + acoustic review issues; never returned to learners. */
    @Column(name = "audio_quality_report", columnDefinition = "nvarchar(max)")
    String audioQualityReport;

    @Enumerated(EnumType.STRING)
    @Column(length = 20)
    Level level;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    DictationStatus status = DictationStatus.DRAFT;

    /**
     * ID chủ đề (khớp categories.id bên api) — tham chiếu thuần, không FK
     * vì bảng categories thuộc api. Phục vụ tab "Gợi ý bài học".
     */
    @Column(name = "category_id")
    Long categoryId;

    /** ID người tạo (khớp users.id bên auth-service) — tham chiếu thuần, không FK. */
    @Column(name = "created_by", length = 36)
    String createdById;

    @OneToMany(mappedBy = "lesson", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("orderIndex ASC")
    @Builder.Default
    List<DictationSentence> sentences = new ArrayList<>();

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    Instant updatedAt;

}
