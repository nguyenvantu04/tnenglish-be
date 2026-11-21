package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa.CollectionJpaRepository;
import jakarta.persistence.EntityManagerFactory;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.jpa.repository.support.JpaRepositoryFactory;
import org.springframework.orm.jpa.EntityManagerFactoryUtils;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.util.List;
import static org.assertj.core.api.Assertions.*;

class PublicTopicCatalogTest {
    @Test void additiveFilterPreservesLegacyGroupsAndHidesDraftsEvenForRetiredTopics() {
        try (var context = new AnnotationConfigApplicationContext(TopicProjectionPersistenceTest.Config.class)) {
            var emf = context.getBean(EntityManagerFactory.class);
            var tx = new TransactionTemplate(context.getBean(PlatformTransactionManager.class));
            tx.executeWithoutResult(s -> {
                var em = EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
                var topic = new VocabularyTopicEntity();
                topic.apply(new TopicSnapshot.Topic(70,"Travel",null,"travel",null,false,2));
                em.persist(topic);
                em.createNativeQuery("insert into categories(name,slug) values ('Book','book')").executeUpdate();
                long group = ((Number)em.createNativeQuery("select max(id) from categories").getSingleResult()).longValue();
                for (boolean published : List.of(true,false)) {
                    em.createNativeQuery("insert into vocabulary_sets(name,access_level,is_published,content_version) values ('Trip','FREE',?1,1)").setParameter(1,published).executeUpdate();
                    long id = ((Number)em.createNativeQuery("select max(id) from vocabulary_sets").getSingleResult()).longValue();
                    em.persist(new CollectionTopicLink(id,70));
                    em.createNativeQuery("insert into vocabulary_set_categories(vocabulary_set_id,category_id) values (?1,?2)").setParameter(1,id).setParameter(2,group).executeUpdate();
                }
                em.flush();
                var repo = new JpaRepositoryFactory(em).getRepository(CollectionJpaRepository.class);
                assertThat(repo.search(null,null,null,true,70L,PageRequest.of(0,10)).getTotalElements()).isEqualTo(1);
                assertThat(repo.search(null,null,"book",true,70L,PageRequest.of(0,10)).getTotalElements()).isEqualTo(1);
                assertThat(repo.search(null,null,"other",true,70L,PageRequest.of(0,10)).getTotalElements()).isZero();
                assertThat(repo.search(null,null,"book",true,null,PageRequest.of(0,10)).getTotalElements()).isEqualTo(1);
                assertThat(repo.search(null,null,null,true,999L,PageRequest.of(0,10)).getTotalElements()).isZero();
                var controller = new VocabularyPublicTopicsController(em);
                var result = controller.list(0,50).data();
                assertThat(result.items()).extracting(VocabularyPublicTopicsController.Topic::id).containsExactly(70L);
                assertThat(result.items().getFirst().active()).isFalse();
            });
        }
    }
}
