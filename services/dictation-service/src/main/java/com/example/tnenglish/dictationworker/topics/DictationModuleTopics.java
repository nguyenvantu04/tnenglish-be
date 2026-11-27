package com.example.tnenglish.dictationworker.topics;

import com.example.tnenglish.common.topics.ModuleTopicStore;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;

/** Service-local database owner. Never fetches or syncs taxonomy from another service. */
@Service
public class DictationModuleTopics {
    private final ModuleTopicStore store;
    public DictationModuleTopics(JdbcTemplate jdbc, PlatformTransactionManager manager) {
        store = new ModuleTopicStore(jdbc, manager);
    }
    public ModuleTopicStore store() { return store; }
}
