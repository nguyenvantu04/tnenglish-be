package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.*;
import org.junit.jupiter.api.*;
import org.springframework.context.annotation.*;
import org.springframework.jdbc.datasource.embedded.*;
import org.springframework.orm.jpa.*;
import org.springframework.orm.jpa.vendor.HibernateJpaVendorAdapter;
import org.springframework.transaction.*;
import org.springframework.transaction.annotation.EnableTransactionManagement;
import org.springframework.transaction.support.TransactionTemplate;
import javax.sql.DataSource;
import java.util.*;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

class TopicProjectionPersistenceTest {
    static AnnotationConfigApplicationContext context;
    static EntityManagerFactory emf;
    static VocabularyTopicProjection projection;
    static VocabularyCollectionTopics assignments;
    static TransactionTemplate tx;
    @Configuration @EnableTransactionManagement(proxyTargetClass=true)
    static class Config {
        @Bean static org.springframework.orm.jpa.support.PersistenceAnnotationBeanPostProcessor persistence() {
            return new org.springframework.orm.jpa.support.PersistenceAnnotationBeanPostProcessor();
        }
        @Bean DataSource dataSource() { return new EmbeddedDatabaseBuilder().setType(EmbeddedDatabaseType.H2).generateUniqueName(true).build(); }
        @Bean LocalContainerEntityManagerFactoryBean entityManagerFactory(DataSource ds) {
            var f=new LocalContainerEntityManagerFactoryBean(); f.setDataSource(ds);
            f.setPackagesToScan("com.example.tnenglish.vocabularyservice.catalog.infrastructure.jpa", "com.example.tnenglish.vocabularyservice.topics");
            f.setJpaVendorAdapter(new HibernateJpaVendorAdapter()); f.setJpaPropertyMap(Map.of("hibernate.hbm2ddl.auto","create-drop")); return f;
        }
        @Bean PlatformTransactionManager transactionManager(EntityManagerFactory f) { return new JpaTransactionManager(f); }
        @Bean VocabularyTopicProjection projection(EntityManagerFactory f) { return new VocabularyTopicProjection(org.springframework.orm.jpa.SharedEntityManagerCreator.createSharedEntityManager(f)); }
        @Bean VocabularyTopicIntegration integration() { return mock(VocabularyTopicIntegration.class); }
        @Bean VocabularyCollectionTopics assignments(VocabularyTopicIntegration i, VocabularyTopicProjection p) { return new VocabularyCollectionTopics(i,p,new ObjectMapper(),true); }
    }
    @BeforeAll static void start() {
        context=new AnnotationConfigApplicationContext(Config.class); emf=context.getBean(EntityManagerFactory.class);
        projection=context.getBean(VocabularyTopicProjection.class); assignments=context.getBean(VocabularyCollectionTopics.class);
        tx=new TransactionTemplate(context.getBean(PlatformTransactionManager.class));
        tx.executeWithoutResult(s->{ var em=org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            em.persist(new VocabularyTopicSyncState());
        });
    }
    @AfterAll static void stop() { if(context!=null)context.close(); }
    TopicSnapshot.Topic topic(long id,String name,boolean active) { return new TopicSnapshot.Topic(id,name,null,"topic-"+id,null,active,0); }
    @Test void atomicSnapshotsRejectLateAndMalformedDataAndPreserveLastGood() {
        projection.apply(new TopicSnapshot(1,5,List.of(topic(1,"Travel",true))));
        projection.apply(new TopicSnapshot(1,3,List.of(topic(1,"Old",true))));
        assertThat(projection.status().revision()).isEqualTo(5);
        assertThat(projection.resolve(List.of(1L)).getFirst().getName()).isEqualTo("Travel");
        assertThatThrownBy(()->projection.apply(new TopicSnapshot(1,6,List.of(topic(2,"New",true),topic(2,"Duplicate",true)))))
            .isInstanceOf(IllegalArgumentException.class);
        assertThat(projection.status().revision()).isEqualTo(5);
        projection.apply(new TopicSnapshot(1,6,List.of(topic(1,"Travel renamed",false))));
        assertThatThrownBy(()->projection.resolve(List.of(1L))).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
        assertThat(projection.status().lastSuccess()).isNotNull();
    }
    @Test void collectionTopicEditsDoNotRewriteLegacyLinksAndStaleEditorsCannotOverwrite() {
        projection.apply(new TopicSnapshot(1,10,List.of(topic(10,"Work",true))));
        long id=tx.execute(s->{var em=org.springframework.orm.jpa.EntityManagerFactoryUtils.getTransactionalEntityManager(emf);
            em.createNativeQuery("insert into vocabulary_sets(name,access_level,is_published,content_version) values ('Legacy','FREE',true,1)").executeUpdate();
            long collection=((Number)em.createNativeQuery("select max(id) from vocabulary_sets").getSingleResult()).longValue();
            em.createNativeQuery("insert into categories(name,slug) values ('Book series','book-series')").executeUpdate();
            long category=((Number)em.createNativeQuery("select max(id) from categories").getSingleResult()).longValue();
            em.createNativeQuery("insert into vocabulary_set_categories(vocabulary_set_id,category_id) values (?1,?2)").setParameter(1,collection).setParameter(2,category).executeUpdate();
            return collection;
        });
        var saved=assignments.save(id,new VocabularyCollectionTopics.Draft(1,List.of(10L)),"admin");
        assertThat(saved.expectedVersion()).isEqualTo(2); assertThat(saved.topicIds()).containsExactly(10L);
        assertThatThrownBy(()->assignments.save(id,new VocabularyCollectionTopics.Draft(1,List.of()),"admin"))
            .isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
        assertThat(assignments.get(id).topicIds()).containsExactly(10L);
        var em=emf.createEntityManager(); try {
            assertThat(((Number)em.createNativeQuery("select count(*) from vocabulary_set_categories where vocabulary_set_id=?1").setParameter(1,id).getSingleResult()).intValue()).isEqualTo(1);
        } finally {em.close();}
    }
}
