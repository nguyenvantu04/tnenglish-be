package com.example.tnenglish.listening.controller;

import com.example.tnenglish.listening.entity.DictationLessonTopic;
import com.example.tnenglish.listening.entity.DictationTopicEntity;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.listening.dto.response.DictationLessonResponse;
import com.example.tnenglish.listening.dto.response.PageResponse;
import com.example.tnenglish.listening.entity.DictationLesson;
import com.example.tnenglish.listening.enums.DictationStatus;
import jakarta.persistence.EntityManager;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.util.List;

@RestController
@RequestMapping("/dictation-lessons/topics")
public class DictationPublicTopicsController {
    private final EntityManager em;
    public DictationPublicTopicsController(@org.springframework.beans.factory.annotation.Qualifier("dictationEntityManager") EntityManager em) { this.em=em; }
    public record Topic(long id,String name,String slug,boolean active) {}
    @GetMapping @Transactional(transactionManager = "dictationTransactions", readOnly=true)
    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30)
    public ApiResponse<PageResponse<Topic>> topics(@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="50") int size) {
        var bounds=bounds(page,size);
        String from=" from DictationTopicEntity t where exists (select 1 from DictationLessonTopic link, DictationLesson l where link.topicId=t.id and link.lessonId=l.id and l.status=:status)";
        long count=em.createQuery("select count(t)"+from,Long.class).setParameter("status",DictationStatus.PUBLISHED).getSingleResult();
        var rows=em.createQuery("select t"+from+" order by t.name,t.id",DictationTopicEntity.class)
            .setParameter("status",DictationStatus.PUBLISHED).setFirstResult(Math.toIntExact(bounds.getOffset())).setMaxResults(size).getResultList().stream()
            .map(t->new Topic(t.getId(),t.getName(),t.getSlug(),t.isActive())).toList();
        return ApiResponse.success("Chủ đề bài nghe đã xuất bản",PageResponse.of(new PageImpl<>(rows,bounds,count)));
    }
    @GetMapping("/{topicId}/lessons") @Transactional(transactionManager = "dictationTransactions", readOnly=true)
    @com.example.tnenglish.common.cache.CatalogCached(seconds = 30)
    public ApiResponse<PageResponse<DictationLessonResponse>> lessons(@PathVariable long topicId,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        if(topicId<=0)throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        var bounds=bounds(page,size);
        String from=" from DictationLesson l where l.status=:status and exists (select 1 from DictationLessonTopic link where link.lessonId=l.id and link.topicId=:topic)";
        long count=em.createQuery("select count(l)"+from,Long.class).setParameter("status",DictationStatus.PUBLISHED).setParameter("topic",topicId).getSingleResult();
        List<DictationLessonResponse> rows=em.createQuery("select l"+from+" order by l.createdAt desc,l.id desc",DictationLesson.class)
            .setParameter("status",DictationStatus.PUBLISHED).setParameter("topic",topicId).setFirstResult(Math.toIntExact(bounds.getOffset())).setMaxResults(size).getResultList().stream()
            .map(l->new DictationLessonResponse(l.getId(),l.getTitle(),l.getDescription(),l.getYoutubeUrl(),l.getAudioUrl(),l.getThumbnailUrl(),l.getLevel(),l.getStatus(),l.getSentences().size(),null,l.getCreatedAt(),l.getUpdatedAt())).toList();
        return ApiResponse.success("Bài nghe theo chủ đề",PageResponse.of(new PageImpl<>(rows,bounds,count)));
    }
    private PageRequest bounds(int page,int size) {
        if(page<0||size<1||size>50||(long)page*size>Integer.MAX_VALUE)throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        return PageRequest.of(page,size);
    }
}
