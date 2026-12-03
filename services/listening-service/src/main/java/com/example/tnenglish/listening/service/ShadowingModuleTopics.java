package com.example.tnenglish.listening.service;

import com.example.tnenglish.common.topics.ModuleTopicStore;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;

/** Service-local database owner. Never fetches or syncs taxonomy from another service. */
@Service
public class ShadowingModuleTopics {
    private final ModuleTopicStore store;
    public ShadowingModuleTopics(@org.springframework.beans.factory.annotation.Qualifier("shadowingJdbc") JdbcTemplate jdbc, @org.springframework.beans.factory.annotation.Qualifier("shadowingTransactions") PlatformTransactionManager manager) {
        store = new ModuleTopicStore(jdbc, manager, "shadowing");
    }
    public ModuleTopicStore store() { return store; }
}
