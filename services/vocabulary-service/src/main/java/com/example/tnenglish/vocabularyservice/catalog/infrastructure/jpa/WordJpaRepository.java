package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface WordJpaRepository extends JpaRepository<WordEntity, Long> {
    @Query("""
            select w from WordEntity w
            where (:wordSetId is null or w.wordSet.id = :wordSetId)
              and (:collectionId is null or w.wordSet.collection.id = :collectionId)
              and (:keyword is null or (lower(w.word) like lower(concat('%', :keyword, '%'))
                   or lower(w.meaning) like lower(concat('%', :keyword, '%'))))
              and (:publishedOnly = false or w.wordSet.collection.published = true)
              and (:excludePremium = false or w.wordSet.collection.accessLevel <> 'PREMIUM')
            """)
    @org.springframework.data.jpa.repository.EntityGraph(attributePaths = {"wordSet", "wordSet.collection"})
    Page<WordEntity> search(
            @Param("wordSetId") Long wordSetId,
            @Param("collectionId") Long collectionId,
            @Param("keyword") String keyword,
            @Param("publishedOnly") boolean publishedOnly,
            @Param("excludePremium") boolean excludePremium,
            Pageable pageable);

    @Query("""
            select count(w) from WordEntity w
            where w.wordSet.collection.published = true
              and w.wordSet.collection.accessLevel = 'PREMIUM'
              and (lower(w.word) like lower(concat('%', :keyword, '%'))
                   or lower(w.meaning) like lower(concat('%', :keyword, '%')))
            """)
    long countPremiumMatches(@Param("keyword") String keyword);

    @Query("""
            select w.wordSet.collection.id, count(w)
            from WordEntity w
            where w.wordSet.collection.id in :ids
            group by w.wordSet.collection.id
            """)
    List<Object[]> countByCollectionIds(@Param("ids") Collection<Long> ids);

    long countByWordSetId(Long wordSetId);

    @Query("""
            select w.wordSet.id, count(w)
            from WordEntity w
            where w.wordSet.id in :ids
            group by w.wordSet.id
            """)
    List<Object[]> countByWordSetIds(@Param("ids") Collection<Long> ids);
}

