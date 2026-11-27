package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.topics.ModuleTopicStore;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;

/** Service-local database owner. Never fetches or syncs taxonomy from another service. */
@Service
public class VocabularyModuleTopics {
    private final ModuleTopicStore store;
    public VocabularyModuleTopics(JdbcTemplate jdbc, PlatformTransactionManager manager) {
        store = new ModuleTopicStore(jdbc, manager);
    }
    public ModuleTopicStore store() { return store; }
}
