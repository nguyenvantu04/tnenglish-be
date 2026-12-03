package com.example.tnenglish.vocabularyservice.topics;

import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import java.util.List;

/** Local taxonomy owner. Shared category synchronization was retired at cutover. */
@Component
@Profile("!test")
public class VocabularyTopicIntegration {
    private final VocabularyModuleTopics local;
    private final VocabularyTopicProjection projection;

    public VocabularyTopicIntegration(VocabularyTopicProjection projection, VocabularyModuleTopics local) {
        this.projection = projection;
        this.local = local;
    }

    public void sync() {
        // Kept for existing clients; local categories must never be replaced remotely.
    }

    public void validate(List<Long> ids) {
        local.store().validate(ids);
    }

    public Status status() { return new Status(false, projection.status(), null); }
    public record Status(boolean enabled, VocabularyTopicProjection.SyncStatus projection, String lastError) {}
}
