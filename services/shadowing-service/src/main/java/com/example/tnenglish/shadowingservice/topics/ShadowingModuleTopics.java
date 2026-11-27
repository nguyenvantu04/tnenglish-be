package com.example.tnenglish.shadowingservice.topics;

import com.example.tnenglish.common.topics.ModuleTopicStore;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;

/** Service-local database owner. Never fetches or syncs taxonomy from another service. */
@Service
public class ShadowingModuleTopics {
    private final ModuleTopicStore store;
    public ShadowingModuleTopics(JdbcTemplate jdbc, PlatformTransactionManager manager) {
        store = new ModuleTopicStore(jdbc, manager);
    }
    public ModuleTopicStore store() { return store; }
}
