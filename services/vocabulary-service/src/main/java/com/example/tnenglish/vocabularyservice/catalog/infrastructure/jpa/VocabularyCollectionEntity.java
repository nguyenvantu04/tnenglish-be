package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.JoinTable;
import jakarta.persistence.ManyToMany;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.HashSet;
import java.util.Set;

@Entity
@Table(name = "vocabulary_sets")
public class VocabularyCollectionEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(nullable = false, length = 200)
    private String name;
    @Column(length = 200)
    private String slug;
    @Column(length = 1000)
    private String description;
    @Column(name = "thumbnail_url", length = 500)
    private String thumbnailUrl;
    @Column(length = 10)
    private String level;
    @Column(name = "access_level", nullable = false, length = 20)
    private String accessLevel;
    @Column(name = "display_order")
    private Integer displayOrder;
    @Column(name = "is_published", nullable = false)
    private boolean published;
    @Column(name = "grouping_mode", length = 20)
    private String groupingMode;
    @Column(name = "content_version", nullable = false)
    private int contentVersion;
    @Column(name = "created_at")
    private Instant createdAt;
    @Column(name = "updated_at")
    private Instant updatedAt;
    @ManyToMany(fetch = FetchType.LAZY)
    @JoinTable(
            name = "vocabulary_set_categories",
            joinColumns = @JoinColumn(name = "vocabulary_set_id"),
            inverseJoinColumns = @JoinColumn(name = "category_id"))
    private Set<VocabularyCategoryEntity> categories = new HashSet<>();

    /** New collections are drafts even when the database default is published. */
    public static VocabularyCollectionEntity createCore(String name, String slug, String description,
            String thumbnailUrl, String accessLevel, String level, Instant now) {
        VocabularyCollectionEntity row = new VocabularyCollectionEntity();
        row.name = name; row.slug = slug; row.description = description; row.thumbnailUrl = thumbnailUrl;
        row.accessLevel = accessLevel; row.level = level; row.published = false; row.displayOrder = 0; row.contentVersion = 1;
        row.createdAt = now; row.updatedAt = now;
        return row;
    }

    public static VocabularyCollectionEntity createCore(String name, String slug, String description,
            String thumbnailUrl, String accessLevel, Instant now) {
        return createCore(name, slug, description, thumbnailUrl, accessLevel, null, now);
    }

    public Long getId() { return id; }
    public String getName() { return name; }
    public String getSlug() { return slug; }
    public String getDescription() { return description; }
    public String getThumbnailUrl() { return thumbnailUrl; }
    public String getLevel() { return level; }
    public String getAccessLevel() { return accessLevel; }
    public Integer getDisplayOrder() { return displayOrder; }
    public boolean isPublished() { return published; }
    public String getGroupingMode() { return groupingMode; }
    public int getContentVersion() { return contentVersion; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public Set<VocabularyCategoryEntity> getCategories() { return categories; }
}
