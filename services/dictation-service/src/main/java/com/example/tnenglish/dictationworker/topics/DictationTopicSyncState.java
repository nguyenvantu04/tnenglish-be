package com.example.tnenglish.dictationworker.topics;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "topic_sync_state")
public class DictationTopicSyncState {
    @Id private Integer id = 1;
    private long revision = -1;
    @Column(name = "last_success") private Instant lastSuccess;
    public long getRevision() { return revision; }
    public Instant getLastSuccess() { return lastSuccess; }
    public void applied(long value) { revision = value; lastSuccess = Instant.now(); }
}
