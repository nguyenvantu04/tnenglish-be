package com.example.tnenglish.common.topics;

import java.util.List;

/** Versioned wire contract only; no shared persistence entities. */
public record TopicSnapshot(int schemaVersion, long revision, List<Topic> topics) {
    public record Topic(long id, String name, String nameEn, String slug, String description,
                        boolean active, long version) {}

    public void validate() {
        if (schemaVersion != 1 || revision < 0 || topics == null || topics.size() > 10000)
            throw new IllegalArgumentException("Invalid topic snapshot");
        var ids = new java.util.HashSet<Long>();
        for (Topic topic : topics) {
            if (topic == null || topic.id() <= 0 || topic.version() < 0 || topic.name() == null
                    || topic.name().isBlank() || topic.name().length() > 100
                    || topic.slug() == null || topic.slug().isBlank() || topic.slug().length() > 100
                    || (topic.nameEn() != null && topic.nameEn().length() > 100)
                    || (topic.description() != null && topic.description().length() > 500)
                    || !ids.add(topic.id())) throw new IllegalArgumentException("Invalid topic entry");
        }
    }
}
