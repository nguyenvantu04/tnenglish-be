package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.repository.DictationTopicProjection;

import org.springframework.stereotype.Component;
import java.util.List;

/** Local taxonomy owner. The old sync endpoint remains a no-op compatibility contract. */
@Component
public class DictationTopicIntegration {
    private final DictationModuleTopics local;
    private final DictationTopicProjection projection;

    public DictationTopicIntegration(DictationTopicProjection projection, DictationModuleTopics local) {
        this.projection = projection;
        this.local = local;
    }

    public void sync() {
        // Categories are edited locally; never overwrite them with an owner snapshot.
    }

    public void validate(List<Long> ids) {
        local.store().validate(ids);
    }

    public Status status() { return new Status(false, projection.status(), null); }
    public record Status(boolean enabled, DictationTopicProjection.SyncStatus projection, String lastError) {}
}
