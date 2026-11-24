package com.example.tnenglish.speakingservice.realtime;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "speaking_event_receipts")
@IdClass(EventReceiptEntity.Key.class)
public class EventReceiptEntity {
    @Id
    @Column(name = "connection_id")
    private UUID connectionId;
    @Id
    @Column(name = "client_event_id", length = 80)
    private String clientEventId;
    @Column(name = "sequence_no", nullable = false)
    private int sequenceNo;
    @Column(name = "event_type", nullable = false, length = 40)
    private String eventType;
    @Column(name = "content_hash", nullable = false, length = 64)
    private String contentHash;
    @Column(name = "accepted_at", nullable = false)
    private Instant acceptedAt;

    public UUID getConnectionId() { return connectionId; }
    public String getClientEventId() { return clientEventId; }
    public int getSequenceNo() { return sequenceNo; }
    public String getContentHash() { return contentHash; }
    public void setConnectionId(UUID connectionId) { this.connectionId = connectionId; }
    public void setClientEventId(String clientEventId) { this.clientEventId = clientEventId; }
    public void setSequenceNo(int sequenceNo) { this.sequenceNo = sequenceNo; }
    public void setEventType(String eventType) { this.eventType = eventType; }
    public void setContentHash(String contentHash) { this.contentHash = contentHash; }
    public void setAcceptedAt(Instant acceptedAt) { this.acceptedAt = acceptedAt; }

    public static class Key implements Serializable {
        private UUID connectionId;
        private String clientEventId;
        public Key() {}
        @Override public boolean equals(Object other) {
            return other instanceof Key key && connectionId.equals(key.connectionId) && clientEventId.equals(key.clientEventId);
        }
        @Override public int hashCode() { return connectionId.hashCode() * 31 + clientEventId.hashCode(); }
    }
}
