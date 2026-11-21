package com.example.tnenglish.topics;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "topic_revision")
public class TopicRevision {
    @Id
    private Integer id;
    private long revision;
    public long getRevision() { return revision; }
    public void advance() { revision = Math.addExact(revision, 1); }
}
