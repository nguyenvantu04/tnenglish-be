package com.example.tnenglish.vocabularyservice.wordlist.infrastructure.jpa;

import com.example.tnenglish.vocabularyservice.catalog.application.PageBounds;
import com.example.tnenglish.vocabularyservice.wordlist.application.SavedWordStore;
import com.example.tnenglish.vocabularyservice.wordlist.domain.SavedWord;
import jakarta.persistence.EntityManager;
import org.springframework.context.annotation.Profile;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;

@Component
@Profile("!test")
@Transactional
public class JpaSavedWordStore implements SavedWordStore {

    private final SavedWordJpaRepository repository;
    private final EntityManager entityManager;

    public JpaSavedWordStore(SavedWordJpaRepository repository, EntityManager entityManager) {
        this.repository = repository;
        this.entityManager = entityManager;
    }

    @Override
    @Transactional(readOnly = true)
    public PageSlice search(String userId, String keyword, Boolean mastered, String source, boolean alphabetical,
                            PageBounds bounds) {
        Sort sort = alphabetical
                ? Sort.by("wordNormalized").ascending()
                : Sort.by("createdAt").descending().and(Sort.by("id").descending());
        Page<SavedWordEntity> page = repository.search(userId, keyword, mastered, source,
                PageRequest.of(bounds.page(), bounds.size(), sort));
        return new PageSlice(page.getContent().stream().map(SavedWordEntity::toDomain).toList(),
                page.getTotalElements());
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<SavedWord> find(String userId, long id) {
        return repository.findByIdAndUserId(id, userId).map(SavedWordEntity::toDomain);
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<SavedWord> findByNormalized(String userId, String wordNormalized) {
        return repository.findByUserIdAndWordNormalized(userId, wordNormalized).map(SavedWordEntity::toDomain);
    }

    @Override
    public SavedWord save(SavedWord word) {
        SavedWordEntity entity;
        if (word.id() == null) {
            entity = SavedWordEntity.from(word);
        } else {
            entity = repository.findByIdAndUserId(word.id(), word.userId())
                    .orElseGet(() -> SavedWordEntity.from(word));
            entity.apply(word);
        }
        return repository.saveAndFlush(entity).toDomain();
    }

    @Override
    public boolean delete(String userId, long id) {
        return repository.deleteOwned(userId, id) > 0;
    }

    @Override
    @Transactional(readOnly = true)
    public long count(String userId, Boolean mastered) {
        return mastered == null
                ? repository.countByUserId(userId)
                : repository.countByUserIdAndMastered(userId, mastered);
    }

    @Override
    @Transactional(readOnly = true)
    public List<SavedWord> practiceCandidates(String userId, int limit) {
        return repository.practiceCandidates(userId, PageRequest.of(0, limit)).stream()
                .map(SavedWordEntity::toDomain)
                .toList();
    }

    @Override
    @Transactional(readOnly = true)
    public List<SavedWord> allPracticeCandidates(String userId, int limit) {
        return repository.allPracticeCandidates(userId, PageRequest.of(0, limit)).stream()
                .map(SavedWordEntity::toDomain)
                .toList();
    }

    /** Tra catalog theo từ (không phân biệt hoa thường). Chỉ lấy từ thuộc bộ đã publish. */
    @Override
    @Transactional(readOnly = true)
    public Optional<CatalogHint> lookupCatalog(String wordNormalized) {
        List<Object[]> rows = entityManager.createQuery("""
                        select w.id, w.meaning, w.pronunciation, w.partOfSpeech, w.audioUrl, w.imageUrl, w.exampleSentence
                        from WordEntity w
                        where lower(w.word) = :word and w.wordSet.collection.published = true
                        order by w.id asc
                        """, Object[].class)
                .setParameter("word", wordNormalized)
                .setMaxResults(1)
                .getResultList();
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        Object[] row = rows.get(0);
        return Optional.of(new CatalogHint((Long) row[0], (String) row[1], (String) row[2], (String) row[3],
                (String) row[4], (String) row[5], (String) row[6]));
    }
}
