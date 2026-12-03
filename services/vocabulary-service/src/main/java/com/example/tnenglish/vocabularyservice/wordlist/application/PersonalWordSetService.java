package com.example.tnenglish.vocabularyservice.wordlist.application;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse;
import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.learning.application.VocabularyWriteGate;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;
import com.example.tnenglish.vocabularyservice.wordlist.infrastructure.jpa.PersonalWordSetEntity;
import com.example.tnenglish.vocabularyservice.wordlist.infrastructure.jpa.SavedWordEntity;
import jakarta.persistence.EntityManager;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.security.SecureRandom;
import java.time.Clock;
import java.util.*;

/** Bộ từ chỉ nhóm SavedWord, không tạo bản sao tiến độ và không mở quyền ghi catalog. */
@Service
@Profile("!test")
@Transactional
public class PersonalWordSetService {
    private static final int MAX_SETS = 100;
    private final EntityManager em;
    private final WordlistService words;
    private final SavedWordStore store;
    private final VocabularyWriteGate gate;
    private final Clock clock;
    private final SecureRandom random = new SecureRandom();
    public PersonalWordSetService(EntityManager em, WordlistService words, SavedWordStore store,
                                  VocabularyWriteGate gate, Clock clock) {
        this.em = em; this.words = words; this.store = store; this.gate = gate; this.clock = clock;
    }
    public record SetView(long id, String name, String description, long wordCount, String shareToken) { }
    // Public projection CỐ Ý không chứa owner/userId, note, nguồn, ID từ hoặc tiến độ.
    public record PublicWord(String word, String meaning, String pronunciation, String partOfSpeech,
                             String contextSentence, String imageUrl) { }
    public record SharedView(String name, String description, List<PublicWord> words) { }
    public record CopyResult(SetView set, int createdWords, int existingWords) { }

    @Transactional(readOnly = true)
    public List<SetView> list(Learner learner) {
        String user = user(learner);
        var sets=em.createQuery("select s from PersonalWordSetEntity s where s.userId=:user order by s.updatedAt desc, s.id desc", PersonalWordSetEntity.class)
                .setParameter("user", user).setMaxResults(MAX_SETS).getResultList();
        if(sets.isEmpty())return List.of();
        Map<Long,Long> counts=new HashMap<>();
        List<Object[]> rows=em.createNativeQuery("SELECT set_id,COUNT_BIG(*) FROM dbo.user_word_set_members WHERE user_id=:user AND set_id IN (:ids) GROUP BY set_id")
                .setParameter("user",user).setParameter("ids",sets.stream().map(s->s.id).toList()).getResultList();
        for(var row:rows)counts.put(((Number)row[0]).longValue(),((Number)row[1]).longValue());
        return sets.stream().map(s->new SetView(s.id,s.name,s.description,counts.getOrDefault(s.id,0L),s.shareToken)).toList();
    }
    public SetView create(Learner learner, String name, String description, UUID requestId) {
        String user = user(learner); gate.assertEnabled(); lockUser(user);
        return view(createEntity(user, name, description, requestId));
    }
    private PersonalWordSetEntity createEntity(String user, String name, String description, UUID requestId) {
        if (requestId == null) invalid();
        var existing = em.createQuery("select s from PersonalWordSetEntity s where s.userId=:user and s.requestId=:request", PersonalWordSetEntity.class)
                .setParameter("user", user).setParameter("request", requestId).getResultStream().findFirst();
        if (existing.isPresent()) return existing.get();
        long count = em.createQuery("select count(s) from PersonalWordSetEntity s where s.userId=:user", Long.class)
                .setParameter("user", user).getSingleResult();
        if (count >= MAX_SETS) invalid();
        PersonalWordSetEntity set = new PersonalWordSetEntity();
        set.userId = user; set.requestId = requestId; set.name = clean(name, 100, true);
        set.description = clean(description, 500, false); set.createdAt = clock.instant(); set.updatedAt = set.createdAt;
        em.persist(set); em.flush(); return set;
    }
    public SetView update(Learner learner, long id, String name, String description) {
        gate.assertEnabled(); var set = owned(user(learner), id, true);
        set.name = clean(name, 100, true); set.description = clean(description, 500, false);
        set.updatedAt = clock.instant(); return view(set);
    }
    public void delete(Learner learner, long id) {
        gate.assertEnabled(); em.remove(owned(user(learner), id, true));
    }
    public SetView share(Learner learner, long id, boolean enabled, boolean rotate) {
        gate.assertEnabled(); var set = owned(user(learner), id, true);
        if (!enabled) set.shareToken = null;
        else if (rotate || set.shareToken == null) {
            byte[] bytes = new byte[32]; random.nextBytes(bytes); set.shareToken = HexFormat.of().formatHex(bytes);
        }
        set.updatedAt = clock.instant(); return view(set);
    }
    public void members(Learner learner, long id, List<Long> ids, boolean add) {
        String user = user(learner); gate.assertEnabled(); var set = owned(user, id, true);
        if (ids == null || ids.isEmpty() || ids.size() > 500 || ids.stream().anyMatch(Objects::isNull)) invalid();
        var unique = new LinkedHashSet<>(ids);
        Long count = em.createQuery("select count(w) from SavedWordEntity w where w.userId=:user and w.id in :ids", Long.class)
                .setParameter("user", user).setParameter("ids", unique).getSingleResult();
        if (count != unique.size()) notFound();
        if(add)em.createNativeQuery("""
                INSERT INTO dbo.user_word_set_members(set_id,word_id,user_id)
                SELECT :set,w.id,:user FROM dbo.user_saved_words w
                WHERE w.user_id=:user AND w.id IN (:ids) AND NOT EXISTS
                (SELECT 1 FROM dbo.user_word_set_members m WITH(UPDLOCK,HOLDLOCK) WHERE m.set_id=:set AND m.word_id=w.id)
                """).setParameter("set",id).setParameter("user",user).setParameter("ids",unique).executeUpdate();
        else em.createNativeQuery("DELETE FROM dbo.user_word_set_members WHERE set_id=:set AND user_id=:user AND word_id IN (:ids)")
                .setParameter("set",id).setParameter("user",user).setParameter("ids",unique).executeUpdate();
        set.updatedAt = clock.instant();
    }
    @Transactional(readOnly = true)
    public List<SavedWord> pool(Learner learner, long id, boolean learningOnly) {
        String user = user(learner); owned(user, id, false);
        return pool(user, id, learningOnly);
    }
    @Transactional(readOnly = true)
    public PageResponse<SavedWord> listWords(Learner learner, long id, String keyword, String status,
                                             String source, String sort, PageBounds bounds) {
        var all = pool(learner, id, false);
        String query = keyword == null ? "" : keyword.strip().toLowerCase(Locale.ROOT);
        if (query.length() > 100 || (status != null && !Set.of("ALL", "LEARNING", "MASTERED").contains(status))
                || (source != null && !source.equals("ALL") && !SavedWord.SOURCES.contains(source))) invalid();
        var filtered = all.stream().filter(w -> query.isEmpty() || w.word().toLowerCase(Locale.ROOT).contains(query)
                        || (w.meaning() != null && w.meaning().toLowerCase(Locale.ROOT).contains(query)))
                .filter(w -> status == null || status.equals("ALL") || w.mastered() == status.equals("MASTERED"))
                .filter(w -> source == null || source.equals("ALL") || source.equals(w.source()))
                .sorted("ALPHABETICAL".equals(sort) ? Comparator.comparing(SavedWord::wordNormalized)
                        : Comparator.comparing(SavedWord::createdAt).thenComparing(SavedWord::id).reversed()).toList();
        long offset = (long) bounds.page() * bounds.size();
        var page = filtered.stream().skip(offset).limit(bounds.size()).toList();
        return PageResponse.of(page, bounds, filtered.size());
    }
    @Transactional(readOnly = true)
    public WordlistService.Counts counts(Learner learner, long id) {
        var all = pool(learner, id, false);
        long mastered = all.stream().filter(SavedWord::mastered).count();
        return new WordlistService.Counts(all.size(), all.size() - mastered, mastered);
    }
    public WordlistService.SaveResult saveWord(Learner learner, long id, WordlistService.SaveCommand command) {
        gate.assertEnabled(); owned(user(learner), id, true);
        var result = words.save(learner, command);
        members(learner, id, List.of(result.word().id()), true);
        return result;
    }
    public WordlistService.BatchImportResult importWords(Learner learner, long id, List<WordlistService.BatchImportItem> items) {
        gate.assertEnabled(); owned(user(learner), id, true);
        var pending=new ArrayList<Long>();
        var result=words.importBatch(learner,items,word->{
            pending.add(word.id());
            if(pending.size()==500){members(learner,id,pending,true);pending.clear();}
        });
        if(!pending.isEmpty())members(learner,id,pending,true);
        return result;
    }
    private List<SavedWord> pool(String user, long id, boolean learningOnly) {
        return em.createNativeQuery("""
                SELECT w.* FROM dbo.user_saved_words w JOIN dbo.user_word_set_members m
                ON m.word_id=w.id AND m.user_id=w.user_id
                WHERE m.set_id=:set AND w.user_id=:user AND (:learning=0 OR w.mastered=0)
                ORDER BY CASE WHEN w.last_reviewed_at IS NULL THEN 0 ELSE 1 END, w.last_reviewed_at, w.created_at, w.id
                """, SavedWordEntity.class).setParameter("set", id).setParameter("user", user)
                .setParameter("learning", learningOnly ? 1 : 0).setMaxResults(WordlistService.MAX_WORDS_PER_USER)
                .getResultList().stream().map(row -> ((SavedWordEntity) row).toDomain()).toList();
    }
    @Transactional(readOnly = true)
    public SharedView shared(String token) {
        var set = tokenSet(token, true);
        return new SharedView(set.name, set.description, pool(set.userId, set.id, false).stream()
                .map(w -> new PublicWord(w.word(), w.meaning(), w.pronunciation(), w.partOfSpeech(), w.contextSentence(), w.imageUrl())).toList());
    }
    public CopyResult copy(Learner learner, String token, UUID requestId) {
        String user = user(learner); gate.assertEnabled();
        if (requestId == null) invalid();
        lockUser(user);
        // Retry cùng requestId trả lại bộ đã tạo; không nhập/cộng tiến độ lần nữa.
        var prior = em.createQuery("select s from PersonalWordSetEntity s where s.userId=:user and s.requestId=:request", PersonalWordSetEntity.class)
                .setParameter("user", user).setParameter("request", requestId).getResultStream().findFirst();
        if (prior.isPresent()) return new CopyResult(view(prior.get()), 0, 0);
        var source = tokenSet(token, true);
        var sourceWords = pool(source.userId, source.id, false);
        var existingWords=store.findByNormalizedBatch(user,sourceWords.stream().map(SavedWord::wordNormalized).toList());
        long missing = sourceWords.stream().filter(w -> !existingWords.containsKey(w.wordNormalized())).count();
        if (store.count(user, null) + missing > WordlistService.MAX_WORDS_PER_USER)
            throw new AppException(VocabularyErrorCode.WORDLIST_FULL);
        var target = createEntity(user, source.name, source.description, requestId);
        int created = 0; var ids = new ArrayList<Long>();
        for (var word : sourceWords) {
            var existing = existingWords.get(word.wordNormalized());
            if (existing != null) { ids.add(existing.id()); continue; }
            // Không đi qua merge/catalog hint: bản sao chỉ nhận nội dung public, tiến độ luôn mới.
            var now = clock.instant();
            var copied = store.save(new SavedWord(null, user, word.word(), word.wordNormalized(), word.meaning(),
                    word.pronunciation(), word.partOfSpeech(), null, null, word.contextSentence(), "MANUAL", null,
                    null, false, 0, 0, null, now, now, word.imageUrl()));
            ids.add(copied.id()); created++;
            existingWords.put(word.wordNormalized(),copied);
        }
        // Mỗi batch nằm trong cùng transaction; mọi từ mới và membership cùng thành công/rollback.
        for (int i = 0; i < ids.size(); i += 500) members(learner, target.id, ids.subList(i, Math.min(ids.size(), i + 500)), true);
        return new CopyResult(view(target), created, sourceWords.size() - created);
    }
    private PersonalWordSetEntity tokenSet(String token, boolean lock) {
        if (token == null || !token.matches("[a-f0-9]{64}")) notFound();
        var query = em.createQuery("select s from PersonalWordSetEntity s where s.shareToken=:token", PersonalWordSetEntity.class).setParameter("token", token);
        if (lock) query.setLockMode(jakarta.persistence.LockModeType.PESSIMISTIC_READ);
        return query.getResultStream().findFirst().orElseThrow(() -> new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
    }
    private PersonalWordSetEntity owned(String user, long id, boolean lock) {
        var query = em.createQuery("select s from PersonalWordSetEntity s where s.id=:id and s.userId=:user", PersonalWordSetEntity.class)
                .setParameter("id", id).setParameter("user", user);
        if (lock) query.setLockMode(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE);
        return query.getResultStream().findFirst().orElseThrow(() -> new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
    }
    private SetView view(PersonalWordSetEntity set) {
        long count = ((Number) em.createNativeQuery("SELECT COUNT_BIG(*) FROM dbo.user_word_set_members WHERE set_id=:id AND user_id=:user")
                .setParameter("id", set.id).setParameter("user", set.userId).getSingleResult()).longValue();
        return new SetView(set.id, set.name, set.description, count, set.shareToken);
    }
    private void lockUser(String user) {
        // JDBC implicit transaction chưa bắt đầu với EXEC; đọc rỗng mở transaction thật trước applock.
        // Không truy cập dữ liệu người khác; khoá theo đúng chủ sở hữu.
        Number result = (Number) em.createNativeQuery("""
                DECLARE @prime int = (SELECT TOP 1 1 FROM sys.objects WHERE 1=0);
                DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=:resource,
                @LockMode='Exclusive', @LockOwner='Transaction', @LockTimeout=10000; SELECT @r;
                """).setParameter("resource", "wordlist-sets:" + user).getSingleResult();
        if (result.intValue() < 0) throw new AppException(VocabularyErrorCode.REVISION_CONFLICT);
    }
    private static String user(Learner learner) {
        if (learner == null || !learner.authenticated() || learner.userId() == null)
            throw new AppException(VocabularyErrorCode.AUTH_REQUIRED);
        return learner.userId();
    }
    private static String clean(String value, int max, boolean required) {
        String text = value == null ? "" : value.strip();
        if ((required && text.isEmpty()) || text.length() > max) invalid();
        return text.isEmpty() ? null : text;
    }
    private static void invalid() { throw new AppException(VocabularyErrorCode.REQUEST_INVALID); }
    private static void notFound() { throw new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND); }
}
