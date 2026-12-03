package com.example.tnenglish.listening.service;

import com.example.tnenglish.common.topics.ModuleTopicStore;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;

/** Service-local database owner. Never fetches or syncs taxonomy from another service. */
@Service
public class DictationModuleTopics {
    private final ModuleTopicStore store;
    public DictationModuleTopics(@org.springframework.beans.factory.annotation.Qualifier("dictationJdbc") JdbcTemplate jdbc, @org.springframework.beans.factory.annotation.Qualifier("dictationTransactions") PlatformTransactionManager manager) {
        store = new ModuleTopicStore(jdbc, manager, "dictation");
    }
    public ModuleTopicStore store() { return store; }
}
