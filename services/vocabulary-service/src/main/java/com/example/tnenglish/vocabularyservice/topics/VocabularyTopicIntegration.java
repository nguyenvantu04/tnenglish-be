package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.topics.TopicOwnerClient;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import java.util.List;

@Component
@Profile("!test")
@EnableScheduling
public class VocabularyTopicIntegration {
    private final TopicOwnerClient owner;
    private VocabularyModuleTopics local;
    @org.springframework.beans.factory.annotation.Autowired
    public VocabularyTopicIntegration(VocabularyTopicProjection projection, VocabularyModuleTopics local) {
        this(projection, "http://localhost", "", false);
        this.local = local;
    }
    private final VocabularyTopicProjection projection;
    private final boolean enabled;
    private volatile String lastError;
    public VocabularyTopicIntegration(VocabularyTopicProjection projection,
            @Value("${app.topics.owner-url:http://localhost:8081}") String url,
            @Value("${app.topics.internal-token:}") String token,
            @Value("${app.topics.enabled:false}") boolean enabled) {
        this.projection = projection; this.owner = new TopicOwnerClient(url, token); this.enabled = enabled;
    }
    @Scheduled(fixedDelayString = "${app.topics.sync-delay-ms:30000}", initialDelayString = "${app.topics.sync-delay-ms:30000}")
    public void scheduled() {
        // Cutover: module taxonomy is owned locally; never import shared metadata again.
        if (local != null || !enabled) return;
        try { sync(); } catch (RuntimeException ex) { lastError = "Topic sync failed; check configuration and mapping"; }
    }
    public void sync() {
        if (local != null) { lastError = null; return; }
        requireEnabled();
        try { projection.apply(owner.snapshot()); lastError = null; }
        catch (RuntimeException ex) { lastError = "Topic sync failed; check configuration and mapping"; throw ex; }
    }
    public void validate(List<Long> ids) {
        if (local != null) { local.store().validate(ids); return; }
        requireEnabled(); owner.validate(ids);
    }
    public Status status() { return new Status(local == null && enabled, projection.status(), lastError); }
    public record Status(boolean enabled, VocabularyTopicProjection.SyncStatus projection, String lastError) {}
    private void requireEnabled() {
        if (!enabled) throw new org.springframework.web.server.ResponseStatusException(
                org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "Shared topics not enabled; migration required");
    }
}
