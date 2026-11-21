package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import com.example.tnenglish.vocabularyservice.catalog.InMemoryCatalogStore;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogQueryService;
import com.example.tnenglish.vocabularyservice.catalog.application.CatalogRecords.*;
import com.example.tnenglish.vocabularyservice.catalog.domain.CatalogAccessPolicy;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.CollectionJpaRepository;
import jakarta.persistence.EntityManagerFactory;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;
import org.springframework.orm.jpa.EntityManagerFactoryUtils;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.time.Instant;
import java.util.List;
import static org.assertj.core.api.Assertions.assertThat;

class CatalogBrowseContractTest {
    @Test void serviceCombinesLevelTopicAndLegacyBookWithoutChangingOldOverloads() {
        var store = new InMemoryCatalogStore();
        var book = new CategoryRecord(2,"Book","book",null,Instant.EPOCH,Instant.EPOCH);
        for (int id = 1; id <= 3; id++) {
            store.addCollection(new CollectionRecord(id,"Trip","trip-" + id,null,null,
                    id == 2 ? "B1" : "A2","FREE",id != 3,id,null,1,List.of(book),1,10,Instant.EPOCH,Instant.EPOCH));
            store.addTopicLink(id,70);
        }
        var service = new CatalogQueryService(store, user -> EntitlementLookup.UNAVAILABLE, new CatalogAccessPolicy());
        assertThat(service.listCollections(null,null,"book",0,20,false,70L," a2 ").items())
                .extracting(item -> item.id()).containsExactly(1L);
        assertThat(service.listCollections(null,null,"other",0,20,false,70L,"A2").items()).isEmpty();
        assertThat(service.listCollections(null,null,"book",0,20,false,999L,"A2").items()).isEmpty();
        assertThat(service.listCollections(null,null,null,0,20,false).items()).hasSize(2);
        assertThat(service.listCollections(null,null,null,0,20,true).items()).hasSize(3);
        assertThat(new CollectionFilter(null,null,null,true).level()).isNull();
    }

    @Test void jpaAppliesAllFiltersBeforePagingAndExcludesDraftCollections() {
        try (var context = new AnnotationConfigApplicationContext(TopicProjectionPersistenceTest.Config.class)) {
            var emf = context.getBean(EntityManagerFactory.class);
            var tx = new TransactionTemplate(context.getBean(PlatformTransactionManager.class));
            tx.executeWithoutResult(status -> {
                var em = EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
                var topic = new VocabularyTopicEntity();
                topic.apply(new TopicSnapshot.Topic(70,"Travel",null,"travel",null,true,1));
                em.persist(topic);
                em.createNativeQuery("insert into categories(name,slug) values ('Book','book')").executeUpdate();
                long book = ((Number) em.createNativeQuery("select max(id) from categories").getSingleResult()).longValue();
                for (int i = 0; i < 4; i++) {
                    em.createNativeQuery("insert into vocabulary_sets(name,access_level,is_published,content_version,level) values ('Trip','FREE',?1,1,?2)")
                            .setParameter(1,i != 3).setParameter(2,i == 0 ? "B1" : "A2").executeUpdate();
                    long id = ((Number) em.createNativeQuery("select max(id) from vocabulary_sets").getSingleResult()).longValue();
                    em.persist(new CollectionTopicLink(id,70));
                    em.createNativeQuery("insert into vocabulary_set_categories(vocabulary_set_id,category_id) values (?1,?2)")
                            .setParameter(1,id).setParameter(2,book).executeUpdate();
                }
                em.flush();
                var repo = new JpaRepositoryFactory(em).getRepository(CollectionJpaRepository.class);
                var result = repo.search(null,null,"book",true,70L,"a2",PageRequest.of(0,1));
                assertThat(result.getTotalElements()).isEqualTo(2);
                assertThat(result.hasNext()).isTrue();
                assertThat(result.getContent()).extracting(row -> row.getLevel()).containsExactly("A2");
                assertThat(repo.search(null,null,"other",true,70L,"A2",PageRequest.of(0,10)).getTotalElements()).isZero();
                assertThat(repo.search(null,null,"book",true,70L,null,PageRequest.of(0,10)).getTotalElements()).isEqualTo(3);
            });
        }
    }
}
