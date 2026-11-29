package com.example.tnenglish.vocabularyservice.home;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.*;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import jakarta.persistence.EntityManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.Clock;
import java.time.Instant;
import java.util.*;

/** Home reads remain inside the vocabulary owner database and entitlement boundary. */
@RestController
@RequestMapping("/vocabulary/me/home")
@Transactional(readOnly = true)
public class VocabularyHomeController {
    private final EntityManager em;
    private final AuthEntitlementClient entitlements;
    private final Clock clock;

    public VocabularyHomeController(EntityManager em, AuthEntitlementClient entitlements, Clock clock) {
        this.em = em;
        this.entitlements = entitlements;
        this.clock = clock;
    }

    public record Collection(long id, String name, String slug, String thumbnailUrl, String level, long totalWords, long wordSetCount) {}
    public record Resume(UUID sessionId, String title, int completed, int total, String mode, Instant updatedAt) {}
    public record Overview(long dueToday, long wordsLearned, Resume resume, String dueTimezone, Instant dueBefore) {}

    private record Access(String user, boolean premium) {}
    private Access access() {
        Learner learner = Learner.fromSecurityContext();
        if (!learner.authenticated()) throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        EntitlementLookup entitlement = entitlements.lookup(learner.userId());
        if (entitlement == EntitlementLookup.UNAVAILABLE || entitlement == EntitlementLookup.NOT_CONSULTED)
            throw new AppException(VocabularyErrorCode.ENTITLEMENT_UNAVAILABLE);
        if (entitlement == EntitlementLookup.DEACTIVATED) throw new AppException(VocabularyErrorCode.ACCOUNT_DEACTIVATED);
        if (entitlement == EntitlementLookup.ABSENT) throw new AppException(VocabularyErrorCode.ACCOUNT_NOT_FOUND);
        return new Access(learner.userId(), learner.admin() || entitlement == EntitlementLookup.PREMIUM);
    }

    @GetMapping("/collections")
    public ApiResponse<List<Collection>> discover() {
        Access access = access();
        // Bounded 4 rows; correlated counts run in SQL, never load all collections/words.
        List<Object[]> rows = em.createQuery("""
            select c.id, c.name, c.slug, c.thumbnailUrl, c.level,
              (select count(w) from WordEntity w where w.wordSet.collection.id = c.id),
              (select count(ws) from WordSetEntity ws where ws.collection.id = c.id)
            from VocabularyCollectionEntity c
            where c.published = true and (:premium = true or c.accessLevel <> 'PREMIUM')
            order by case when exists (select 1 from UserVocabularyProgressEntity p, WordEntity w
              where p.userId = :user and p.vocabularyId = w.id and p.status <> 'NEW' and w.wordSet.collection.id = c.id) then 0 else 1 end,
              c.displayOrder, c.id
            """, Object[].class)
            .setParameter("premium", access.premium()).setParameter("user", access.user()).setMaxResults(4).getResultList();
        List<Collection> cards = rows.stream().map(r -> new Collection(((Number)r[0]).longValue(), (String)r[1], (String)r[2], (String)r[3], (String)r[4], ((Number)r[5]).longValue(), ((Number)r[6]).longValue())).toList();
        return ApiResponse.success("Khám phá bộ từ đã xuất bản có quyền truy cập", cards);
    }

    @GetMapping
    public ApiResponse<Overview> overview() {
        Access access = access();
        Instant cutoff = SessionEngine.endOfToday(clock);
        long due = em.createQuery("""
            select count(p) from UserVocabularyProgressEntity p, WordEntity w
            join w.wordSet ws join ws.collection c
            where p.userId = :user and p.vocabularyId = w.id and p.status <> 'NEW'
              and p.nextReviewAt is not null and p.nextReviewAt < :cutoff
              and c.published = true and (:premium = true or c.accessLevel <> 'PREMIUM')
            """, Long.class).setParameter("user", access.user()).setParameter("cutoff", cutoff).setParameter("premium", access.premium()).getSingleResult();
        long learned = em.createQuery("select count(p) from UserVocabularyProgressEntity p where p.userId = :user and p.status <> 'NEW'", Long.class)
            .setParameter("user", access.user()).getSingleResult();
        // A newly-created session with no accepted answer is not a continuing lesson.
        List<Object[]> rows = em.createQuery("""
            select s.id, s.mode, s.updatedAt,
              (select count(distinct i.vocabularyId) from SessionItemEntity i where i.sessionId=s.id and i.state='DONE'
                and not exists (select 1 from SessionItemEntity pending where pending.sessionId=s.id and pending.vocabularyId=i.vocabularyId and pending.state<>'DONE')),
              (select count(distinct i.vocabularyId) from SessionItemEntity i where i.sessionId=s.id)
            from PracticeSessionEntity s where s.userId=:user and s.status='ACTIVE' and s.expiresAt>:now
              and exists (select 1 from SessionItemEntity i where i.sessionId=s.id and i.state='DONE')
              and not exists (select 1 from SessionItemEntity i, WordEntity w join w.wordSet ws join ws.collection c
                where i.sessionId=s.id and i.vocabularyId=w.id and (c.published=false or (:premium=false and c.accessLevel='PREMIUM')))
              and not exists (select 1 from SessionItemEntity i where i.sessionId=s.id and not exists (select 1 from WordEntity w where w.id=i.vocabularyId))
            order by s.updatedAt desc, s.id
            """, Object[].class).setParameter("user", access.user()).setParameter("now", clock.instant()).setParameter("premium", access.premium()).setMaxResults(1).getResultList();
        Resume resume = null;
        if (!rows.isEmpty()) {
            Object[] r = rows.getFirst();
            int done = ((Number)r[3]).intValue(), total = ((Number)r[4]).intValue();
            if (done < total) resume = new Resume((UUID)r[0], null, done, total, (String)r[1], (Instant)r[2]);
        }
        return ApiResponse.success("Tiến độ học từ vựng", new Overview(due, learned, resume, "Asia/Ho_Chi_Minh", cutoff));
    }
}
