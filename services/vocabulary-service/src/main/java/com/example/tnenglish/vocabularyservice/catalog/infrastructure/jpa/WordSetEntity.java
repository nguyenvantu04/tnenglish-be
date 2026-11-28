package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.time.Instant;

@Entity
@Table(name = "word_sets")
public class WordSetEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(nullable = false, length = 200)
    private String name;
    @Column(length = 500)
    private String description;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "vocabulary_set_id", nullable = false)
    private VocabularyCollectionEntity collection;
    @Column(name = "display_order", nullable = false)
    private int displayOrder;
    @Column(name = "group_key", length = 80)
    private String groupKey;
    @Column(name = "group_label", length = 120)
    private String groupLabel;
    @Column(name = "group_sort_order")
    private Integer groupSortOrder;
    @Column(name = "cefr_level", length = 10)
    private String cefrLevel;
    @Column(name = "created_at")
    private Instant createdAt;
    @Column(name = "updated_at")
    private Instant updatedAt;

    public static WordSetEntity createCore(VocabularyCollectionEntity collection, String name,
            String description, int displayOrder, Instant now) {
        WordSetEntity row = new WordSetEntity();
        row.collection = java.util.Objects.requireNonNull(collection);
        row.name = java.util.Objects.requireNonNull(name);
        row.description = description;
        row.displayOrder = displayOrder;
        row.createdAt = java.util.Objects.requireNonNull(now);
        row.updatedAt = now;
        return row;
    }

    public Long getId() { return id; }
    public String getName() { return name; }
    public String getDescription() { return description; }
    public VocabularyCollectionEntity getCollection() { return collection; }
    public int getDisplayOrder() { return displayOrder; }
    public String getGroupKey() { return groupKey; }
    public String getGroupLabel() { return groupLabel; }
    public Integer getGroupSortOrder() { return groupSortOrder; }
    /** Effective learning level: single-level collections always own the level. */
    public String getCefrLevel() {
        String inherited = collection.getLevel();
        if (com.example.tnenglish.common.classification.CefrLevels.inherits(inherited)) return inherited;
        return "NON_CEFR".equals(inherited) ? null : cefrLevel;
    }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}
