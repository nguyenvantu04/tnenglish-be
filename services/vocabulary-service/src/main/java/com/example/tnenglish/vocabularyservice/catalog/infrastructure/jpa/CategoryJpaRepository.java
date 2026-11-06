package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface CategoryJpaRepository extends JpaRepository<VocabularyCategoryEntity, Long> {
    @Query("""
            select c from VocabularyCategoryEntity c
            where :keyword is null or lower(c.name) like lower(concat('%', :keyword, '%'))
            """)
    Page<VocabularyCategoryEntity> search(@Param("keyword") String keyword, Pageable pageable);
}

