package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;
import java.io.Serializable;
import java.util.Objects;

@Entity
@Table(name = "content_learning_goals")
@IdClass(CollectionGoalLink.Key.class)
public class CollectionGoalLink {
    @Id @Column(name = "content_kind", length = 20) private String contentKind;
    @Id @Column(name = "content_id", length = 100) private String contentId;
    @Id @Column(name = "goal_code", length = 30) private String goalCode;
    protected CollectionGoalLink() {}

    public static class Key implements Serializable {
        public String contentKind;
        public String contentId;
        public String goalCode;
        public Key() {}
        @Override public boolean equals(Object other) {
            return other instanceof Key key && Objects.equals(contentKind,key.contentKind)
                    && Objects.equals(contentId,key.contentId) && Objects.equals(goalCode,key.goalCode);
        }
        @Override public int hashCode() { return Objects.hash(contentKind,contentId,goalCode); }
    }
}
