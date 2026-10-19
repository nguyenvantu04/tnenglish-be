package com.example.tnenglish.entity;

import com.example.tnenglish.enums.Level;
import com.example.tnenglish.enums.Plan;
import jakarta.persistence.*;
import lombok.*;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.util.HashSet;
import java.util.Set;

/**
 * VocabularySet là một "bộ từ vựng" / sách học (ví dụ: Destination C1 & C2, Destination B2, ...).
 * Mỗi VocabularySet:
 *  - Thuộc nhiều Category (tag) -> filter ở UI (IELTS, TOEIC, ...).
 *  - Bao gồm nhiều WordSet (các unit / chapter bên trong).
 *  - Có thể yêu cầu PREMIUM (hiển thị badge PRO).
 */
@Entity
@Table(name = "vocabulary_sets")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class VocabularySet {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    @Column(nullable = false, length = 200)
    String name;

    @Column(unique = true, length = 200)
    String slug;

    @Column(length = 1000)
    String description;

    @Column(name = "thumbnail_url")
    String thumbnailUrl;

    @Enumerated(EnumType.STRING)
    @Column(length = 10)
    Level level;

    @Enumerated(EnumType.STRING)
    @Column(name = "access_level", nullable = false, length = 20)
    @Builder.Default
    Plan plan = Plan.FREE ;


    @ManyToMany(fetch = FetchType.LAZY)
    @JoinTable(
            name = "vocabulary_set_categories",
            joinColumns = @JoinColumn(
                    name = "vocabulary_set_id",
                    foreignKey = @ForeignKey(name = "fk_vsc_vocabulary_set")),
            inverseJoinColumns = @JoinColumn(
                    name = "category_id",
                    foreignKey = @ForeignKey(name = "fk_vsc_category"))
    )
    @Builder.Default
    Set<Category> categories = new HashSet<>();

    @Column(name = "display_order")
    @Builder.Default
    Integer displayOrder = 0;

    /** Cờ ẩn / hiện (chưa publish vẫn lưu được). */
    @Column(name = "is_published", nullable = false)
    @Builder.Default
    Boolean isPublished = true;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    Instant updatedAt;

}
