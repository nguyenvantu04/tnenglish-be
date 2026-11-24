package com.example.tnenglish.speakingservice.realtime;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface EventReceiptRepository extends JpaRepository<EventReceiptEntity, EventReceiptEntity.Key> {
    Optional<EventReceiptEntity> findByConnectionIdAndClientEventId(UUID connectionId, String clientEventId);
    Optional<EventReceiptEntity> findByConnectionIdAndSequenceNo(UUID connectionId, int sequenceNo);
}
