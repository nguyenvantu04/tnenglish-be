package com.example.tnenglish.listening.entity;

import jakarta.persistence.*;

@Entity
@Table(name = "dictation_lesson_topics", schema = "dictation")
public class DictationLessonTopic {
    @Id @Column(name = "lesson_id") private Long lessonId;
    @Column(name = "topic_id") private Long topicId;
    @Version private long version;
    protected DictationLessonTopic() {}
    public DictationLessonTopic(long lessonId) { this.lessonId = lessonId; }
    public Long getTopicId() { return topicId; }
    public long getVersion() { return version; }
    public void setTopicId(Long topicId) { this.topicId = topicId; }
}
