package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface WordSetJpaRepository extends JpaRepository<WordSetEntity, Long> {
    Page<WordSetEntity> findByCollectionId(Long collectionId, Pageable pageable);

    @Query("""
            select w.collection.id, count(w)
            from WordSetEntity w
            where w.collection.id in :ids
            group by w.collection.id
            """)
    List<Object[]> countByCollectionIds(@Param("ids") Collection<Long> ids);
}

