package com.example.tnenglish.listening.config;

import com.zaxxer.hikari.HikariDataSource;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.context.properties.bind.Bindable;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.orm.jpa.JpaTransactionManager;
import org.springframework.orm.jpa.LocalContainerEntityManagerFactoryBean;
import org.springframework.orm.jpa.SharedEntityManagerCreator;
import org.springframework.orm.jpa.vendor.HibernateJpaVendorAdapter;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.EnableTransactionManagement;

import java.util.Map;

/** One physical datasource, JPA unit and transaction manager for the whole service. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(DataSourceProperties.class)
@EnableTransactionManagement
public class ListeningPersistence {
    @Bean(name = {"dataSource", "listeningDataSource", "dictationDataSource", "shadowingDataSource"}, destroyMethod = "close")
    HikariDataSource dataSource(DataSourceProperties properties, Environment environment) {
        HikariDataSource source = properties.initializeDataSourceBuilder().type(HikariDataSource.class).build();
        try {
            Binder.get(environment).bind("spring.datasource.hikari", Bindable.ofInstance(source));
            DatabaseConfiguration.verify(source, environment);
            return source;
        } catch (RuntimeException error) {
            source.close();
            throw error;
        }
    }

    @Bean(name = {"jdbcTemplate", "listeningJdbc", "dictationJdbc", "shadowingJdbc"})
    JdbcTemplate jdbcTemplate(HikariDataSource source) { return new JdbcTemplate(source); }

    @Bean(name = {"entityManagerFactory", "listeningEntityManagerFactory", "dictationEntityManagerFactory", "shadowingEntityManagerFactory"})
    LocalContainerEntityManagerFactoryBean entityManagerFactory(HikariDataSource source) {
        var factory = new LocalContainerEntityManagerFactoryBean();
        factory.setDataSource(source);
        factory.setPersistenceUnitName("listening");
        factory.setPackagesToScan("com.example.tnenglish.listening.entity");
        var vendor = new HibernateJpaVendorAdapter();
        vendor.setGenerateDdl(false);
        factory.setJpaVendorAdapter(vendor);
        factory.setJpaPropertyMap(Map.of("hibernate.hbm2ddl.auto", "none",
                "hibernate.use_nationalized_character_data", "true",
                "hibernate.physical_naming_strategy", "org.hibernate.boot.model.naming.CamelCaseToUnderscoresNamingStrategy"));
        return factory;
    }

    @Bean(name = {"transactionManager", "listeningTransactions", "dictationTransactions", "shadowingTransactions"})
    PlatformTransactionManager transactionManager(@Qualifier("entityManagerFactory") EntityManagerFactory factory) {
        return new JpaTransactionManager(factory);
    }

    @Bean(name = {"listeningEntityManager", "dictationEntityManager", "shadowingEntityManager"})
    EntityManager entityManager(@Qualifier("entityManagerFactory") EntityManagerFactory factory) {
        return SharedEntityManagerCreator.createSharedEntityManager(factory);
    }
}
