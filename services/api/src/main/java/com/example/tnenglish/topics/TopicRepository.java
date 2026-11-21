package com.example.tnenglish.topics;

import org.springframework.data.jpa.repository.JpaRepository;

public interface TopicRepository extends JpaRepository<TopicEntity, Long> {
    boolean existsByNameIgnoreCase(String name);
}
