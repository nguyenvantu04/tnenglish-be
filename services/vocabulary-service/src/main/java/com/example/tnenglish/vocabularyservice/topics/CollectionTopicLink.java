package com.example.tnenglish.vocabularyservice.topics;

import jakarta.persistence.*;

@Entity
@Table(name = "vocabulary_collection_topics", uniqueConstraints = @UniqueConstraint(columnNames = {"collection_id", "topic_id"}))
public class CollectionTopicLink {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(name = "collection_id", nullable = false) private long collectionId;
    @Column(name = "topic_id", nullable = false) private long topicId;
    protected CollectionTopicLink() {}
    public CollectionTopicLink(long collectionId, long topicId) { this.collectionId = collectionId; this.topicId = topicId; }
    public long getTopicId() { return topicId; }
}
