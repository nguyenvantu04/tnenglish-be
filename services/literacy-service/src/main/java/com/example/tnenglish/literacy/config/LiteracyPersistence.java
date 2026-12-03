package com.example.tnenglish.literacy.config;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.context.properties.bind.Bindable;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.JdbcTransactionManager;
import org.springframework.transaction.PlatformTransactionManager;

/** A single service datasource and JDBC transaction manager. Existing qualifiers are aliases only. */
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties(DataSourceProperties.class)
public class LiteracyPersistence {
    @Bean(name = {"dataSource", "literacyDataSource", "readingDataSource", "writingDataSource"}, destroyMethod = "close")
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

    @Bean(name = {"jdbcTemplate", "literacyJdbc", "readingJdbc", "writingJdbc"})
    JdbcTemplate jdbcTemplate(HikariDataSource source) { return new JdbcTemplate(source); }

    @Bean(name = {"transactionManager", "literacyTransactions", "readingTransactions", "writingTransactions"})
    PlatformTransactionManager transactionManager(HikariDataSource source) {
        return new JdbcTransactionManager(source);
    }
}
