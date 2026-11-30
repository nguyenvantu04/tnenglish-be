package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import jakarta.persistence.EntityManager;
import org.springframework.context.annotation.Profile;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Local metadata only; never exposes draft content or calls the owner during learner reads. */
@RestController
@Profile("!test")
@RequestMapping("/vocabulary/topics")
public class VocabularyPublicTopicsController {
    private final EntityManager em;
    public VocabularyPublicTopicsController(EntityManager em) { this.em = em; }
    public record Topic(long id, String name, String slug, boolean active) {}
    @GetMapping @Transactional(readOnly = true)
    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30)
    public ApiResponse<PageResponse<Topic>> list(@RequestParam(defaultValue="0") int page,
            @RequestParam(defaultValue="50") int size) {
        var bounds = PageBounds.parse(page,size);
        if ((long) page * size > Integer.MAX_VALUE)
            throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.BAD_REQUEST, "Page offset too large");
        String condition = " from VocabularyTopicEntity t where exists (select 1 from CollectionTopicLink l, VocabularyCollectionEntity c where l.topicId=t.id and l.collectionId=c.id and c.published=true)";
        long count = em.createQuery("select count(t)"+condition,Long.class).getSingleResult();
        var topics = em.createQuery("select t"+condition+" order by t.name,t.id",VocabularyTopicEntity.class)
                .setFirstResult(Math.toIntExact((long)page*size)).setMaxResults(size).getResultList().stream()
                .map(t->new Topic(t.getId(),t.getName(),t.getSlug(),t.isActive())).toList();
        return ApiResponse.success("Chủ đề bộ từ đã xuất bản",PageResponse.of(topics,bounds,count));
    }
}
