package com.example.tnenglish.listening.controller;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.listening.enums.DictationStatus;
import com.example.tnenglish.listening.util.DictationCurrentUserIdProvider;
import jakarta.persistence.EntityManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.List;

/** Metadata only; no draft, transcript or other learner's result crosses this boundary. */
@RestController
@RequestMapping("/dictation-lessons/home")
@Transactional(transactionManager = "dictationTransactions", readOnly = true)
public class DictationHomeController {
    private final EntityManager em;
    private final DictationCurrentUserIdProvider users;

    public DictationHomeController(@org.springframework.beans.factory.annotation.Qualifier("dictationEntityManager") EntityManager em, DictationCurrentUserIdProvider users) {
        this.em = em;
        this.users = users;
    }

    public record Lesson(long id, String title, String thumbnailUrl, String level, int sentenceCount, double durationSeconds) {}
    public record Resume(Lesson lesson, int completed, long sentenceId, Instant practicedAt) {}

    @GetMapping("/lessons")
    public ApiResponse<List<Lesson>> discover() {
        var rows = em.createQuery("""
            select l.id,l.title,l.thumbnailUrl,l.level,count(s),coalesce(max(s.endTime),0.0)
            from DictationLesson l join l.sentences s where l.status=:status
            group by l.id,l.title,l.thumbnailUrl,l.level,l.createdAt
            order by l.createdAt desc,l.id desc
            """, Object[].class).setParameter("status", DictationStatus.PUBLISHED).setMaxResults(5).getResultList();
        return ApiResponse.success("Khám phá bài luyện đã xuất bản", rows.stream().map(this::lesson).toList());
    }

    @GetMapping("/resume")
    public ApiResponse<Resume> resume() {
        String user = users.getCurrentUserId();
        var rows = em.createQuery("""
            select l.id,l.title,l.thumbnailUrl,l.level,
              (select count(s) from DictationSentence s where s.lesson=l),
              (select coalesce(max(s.endTime),0.0) from DictationSentence s where s.lesson=l),
              (select count(r) from DictationResult r where r.userId=:user and r.sentence.lesson=l and r.accuracy>=100.0),
              max(result.completedAt)
            from DictationResult result join result.sentence sent join sent.lesson l
            where result.userId=:user and l.status=:status
              and exists (select 1 from DictationSentence s where s.lesson=l and not exists
                (select 1 from DictationResult r where r.userId=:user and r.sentence=s and r.accuracy>=100.0))
            group by l.id,l.title,l.thumbnailUrl,l.level
            order by max(result.completedAt) desc,l.id desc
            """, Object[].class).setParameter("user", user).setParameter("status", DictationStatus.PUBLISHED).setMaxResults(1).getResultList();
        if (rows.isEmpty()) return ApiResponse.success("Chưa có bài đang học", null);
        Object[] row = rows.getFirst();
        List<Long> next = em.createQuery("""
            select s.id from DictationSentence s where s.lesson.id=:lesson and not exists
            (select 1 from DictationResult r where r.userId=:user and r.sentence=s and r.accuracy>=100.0)
            order by s.orderIndex,s.id
            """, Long.class).setParameter("lesson", row[0]).setParameter("user", user).setMaxResults(1).getResultList();
        if (next.isEmpty()) return ApiResponse.success("Đã hoàn thành", null);
        return ApiResponse.success("Tiếp tục từ câu chưa hoàn thành", new Resume(lesson(row), ((Number)row[6]).intValue(), next.getFirst(), (Instant)row[7]));
    }

    private Lesson lesson(Object[] row) {
        return new Lesson(((Number)row[0]).longValue(), (String)row[1], (String)row[2], row[3] == null ? null : row[3].toString(), ((Number)row[4]).intValue(), ((Number)row[5]).doubleValue());
    }
}
