package com.example.tnenglish.entity;

import com.example.tnenglish.enums.DictationStatus;
import com.example.tnenglish.enums.Level;
import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "dictation_lessons")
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

    @Column(name = "youtube_url", nullable = false, length = 500)
    String youtubeUrl;

    @Column(name = "audio_url", length = 500)
    String audioUrl;

    @Column(name = "thumbnail_url", length = 500)
    String thumbnailUrl;

    @Enumerated(EnumType.STRING)
    @Column(length = 20)
    Level level;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    DictationStatus status = DictationStatus.DRAFT;

    /**
     * Chủ đề của bài — dùng chung bảng {@code categories} (entity Category đã có sẵn).
     * Phục vụ tab "Gợi ý bài học": gợi ý các bài khác cùng chủ đề.
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "category_id")
    Category category;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "created_by")
    User createdBy;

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
