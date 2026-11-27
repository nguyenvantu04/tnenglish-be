package com.example.tnenglish.vocabularyservice.wordlist.infrastructure.jpa;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "user_word_sets")
public class PersonalWordSetEntity {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    public Long id;
    @Column(name = "user_id", nullable = false, length = 36)
    public String userId;
    @Column(name = "request_id", nullable = false)
    public UUID requestId;
    @Column(nullable = false, length = 100)
    public String name;
    @Column(length = 500)
    public String description;
    @Column(name = "share_token", length = 64)
    public String shareToken;
    @Column(name = "created_at", nullable = false)
    public Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    public Instant updatedAt;
    public PersonalWordSetEntity() { }
}
