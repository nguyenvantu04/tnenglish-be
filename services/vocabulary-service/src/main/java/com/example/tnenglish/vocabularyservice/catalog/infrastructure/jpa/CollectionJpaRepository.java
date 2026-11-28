package com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface CollectionJpaRepository extends JpaRepository<VocabularyCollectionEntity, Long> {
    Optional<VocabularyCollectionEntity> findBySlug(String slug);

    @Query("""
            select c from VocabularyCollectionEntity c
            where (:publishedOnly = false or c.published = true)
              and (:keyword is null or lower(c.name) like lower(concat('%', :keyword, '%')))
              and (:categoryId is null or exists (
                    select 1 from c.categories cat where cat.id = :categoryId))
              and (:categorySlug is null or exists (
                    select 1 from c.categories cat where cat.slug = :categorySlug))
              and (:level is null or upper(c.level) = upper(:level)
                   or ((c.level is null or c.level in ('MULTI','UNKNOWN')) and exists (
                       select 1 from WordSetEntity s where s.collection.id=c.id and s.cefrLevel=:level)))
              and (:goal is null or exists (
                    select 1 from CollectionGoalLink g where g.contentKind='VOCABULARY'
                      and g.contentId=cast(c.id as string) and g.goalCode=:goal))
              and (:topicId is null or exists (
                    select 1 from CollectionTopicLink link where link.collectionId = c.id and link.topicId = :topicId))
            """)
    Page<VocabularyCollectionEntity> search(
            @Param("keyword") String keyword,
            @Param("categoryId") Long categoryId,
            @Param("categorySlug") String categorySlug,
            @Param("publishedOnly") boolean publishedOnly,
            @Param("topicId") Long topicId,
            @Param("level") String level,
            @Param("goal") String goal,
            Pageable pageable);

    default Page<VocabularyCollectionEntity> search(String keyword, Long categoryId, String categorySlug,
            boolean publishedOnly, Long topicId, String level, Pageable pageable) {
        return search(keyword, categoryId, categorySlug, publishedOnly, topicId, level, null, pageable);
    }

    default Page<VocabularyCollectionEntity> search(String keyword, Long categoryId, String categorySlug,
            boolean publishedOnly, Long topicId, Pageable pageable) {
        return search(keyword, categoryId, categorySlug, publishedOnly, topicId, null, pageable);
    }

    long countByPublishedTrue();

    @Query("""
            select distinct c from VocabularyCollectionEntity c
            left join fetch c.categories
            where c.id in :ids
            """)
    List<VocabularyCollectionEntity> findWithCategoriesByIdIn(@Param("ids") Collection<Long> ids);
}
