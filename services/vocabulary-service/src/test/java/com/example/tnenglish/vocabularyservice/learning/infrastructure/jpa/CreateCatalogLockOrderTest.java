package com.example.tnenglish.vocabularyservice.learning.infrastructure.jpa;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.VocabularyCollectionEntity;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import jakarta.persistence.TypedQuery;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.Arrays;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

/** Adapter call-order proof only: mock EntityManager cannot certify database lock lifetime or isolation. */
class CreateCatalogLockOrderTest {
    @Test
    void locksDistinctParentsInAscendingOrderBeforeSecondScalarReadAndRejectsSecondAcquisition() {
        EntityManager em = mock(EntityManager.class);
        TypedQuery<Object[]> query = query(em);
        var low = new VocabularyCollectionEntity(); var high = new VocabularyCollectionEntity();
        when(em.find(VocabularyCollectionEntity.class, 2L, LockModeType.PESSIMISTIC_WRITE)).thenReturn(low);
        when(em.find(VocabularyCollectionEntity.class, 9L, LockModeType.PESSIMISTIC_WRITE)).thenReturn(high);
        List<Object[]> rows = Arrays.asList(row(7, 70, 9), row(8, 80, 2), row(9, 80, 2));
        when(query.getResultList()).thenReturn(rows, rows);
        var adapter = adapter(em);
        adapter.write(Instant.EPOCH, tx -> {
            assertThat(tx.lockCreateCatalog("DAILY_DUE", null, List.of(9L, 7L, 8L))).hasSize(3);
            assertThatThrownBy(() -> tx.lockCreateCatalog("DAILY_DUE", null, List.of(7L)))
                    .isInstanceOf(AppException.class);
            return null;
        });
        var order = inOrder(em, query);
        order.verify(query).getResultList();
        order.verify(em).find(VocabularyCollectionEntity.class, 2L, LockModeType.PESSIMISTIC_WRITE);
        order.verify(em).refresh(low, LockModeType.PESSIMISTIC_WRITE);
        order.verify(em).find(VocabularyCollectionEntity.class, 9L, LockModeType.PESSIMISTIC_WRITE);
        order.verify(em).refresh(high, LockModeType.PESSIMISTIC_WRITE);
        order.verify(query).getResultList();
        verify(em, times(2)).find(eq(VocabularyCollectionEntity.class), anyLong(), eq(LockModeType.PESSIMISTIC_WRITE));
    }

    @Test
    void membershipDriftFailsClosedWithoutLockingNewlyDiscoveredParent() {
        EntityManager em = mock(EntityManager.class);
        TypedQuery<Object[]> query = query(em);
        var parent = new VocabularyCollectionEntity();
        when(em.find(VocabularyCollectionEntity.class, 9L, LockModeType.PESSIMISTIC_WRITE)).thenReturn(parent);
        when(query.getResultList()).thenReturn(Arrays.<Object[]>asList(row(7, 70, 9)), Arrays.<Object[]>asList(row(7, 71, 1)));
        assertThatThrownBy(() -> adapter(em).write(Instant.EPOCH,
                tx -> tx.lockCreateCatalog("DAILY_DUE", null, List.of(7L))))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode()).isEqualTo(VocabularyErrorCode.REVISION_CONFLICT);
        verify(em, never()).find(VocabularyCollectionEntity.class, 1L, LockModeType.PESSIMISTIC_WRITE);
    }

    @Test
    void disappearanceAfterParentLockRejectsAndNullInputsNeverQueryCatalog() {
        EntityManager em = mock(EntityManager.class);
        TypedQuery<Object[]> query = query(em);
        when(em.find(VocabularyCollectionEntity.class, 9L, LockModeType.PESSIMISTIC_WRITE)).thenReturn(new VocabularyCollectionEntity());
        when(query.getResultList()).thenReturn(Arrays.<Object[]>asList(row(7, 70, 9)), List.of());
        assertThatThrownBy(() -> adapter(em).write(Instant.EPOCH,
                tx -> tx.lockCreateCatalog("WORD_SET", 70L, List.of(7L))))
                .isInstanceOf(AppException.class)
                .extracting(ex -> ((AppException) ex).getErrorCode()).isEqualTo(VocabularyErrorCode.RESOURCE_NOT_FOUND);
        EntityManager untouched = mock(EntityManager.class);
        var invalid = adapter(untouched);
        assertThatThrownBy(() -> invalid.write(Instant.EPOCH, tx -> tx.lockCreateCatalog(null, null, List.of(7L))))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> invalid.write(Instant.EPOCH, tx -> tx.lockCreateCatalog("DAILY_DUE", null, null)))
                .isInstanceOf(AppException.class);
        assertThatThrownBy(() -> invalid.write(Instant.EPOCH, tx -> tx.lockCreateCatalog("DAILY_DUE", null, Arrays.asList(7L, null))))
                .isInstanceOf(AppException.class);
        verifyNoInteractions(untouched);
    }

    @SuppressWarnings("unchecked")
    private TypedQuery<Object[]> query(EntityManager em) {
        TypedQuery<Object[]> query = mock(TypedQuery.class);
        when(em.createQuery(anyString(), eq(Object[].class))).thenReturn(query);
        when(query.setParameter(eq("ids"), anyList())).thenReturn(query);
        return query;
    }

    private JpaLearningPersistence adapter(EntityManager em) {
        var adapter = new JpaLearningPersistence(new ObjectMapper());
        ReflectionTestUtils.setField(adapter, "em", em);
        return adapter;
    }

    private Object[] row(long word, long set, long parent) {
        return new Object[] { word, set, parent, true, "FREE" };
    }
}
