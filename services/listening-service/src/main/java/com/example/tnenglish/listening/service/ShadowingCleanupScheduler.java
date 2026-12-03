package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.repository.ShadowingAttemptRepository;
import com.example.tnenglish.listening.storage.ShadowingFileStorage;
import lombok.AccessLevel;
import lombok.experimental.FieldDefaults;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.nio.file.Path;
import java.time.Duration;
import java.time.Instant;
import java.util.List;

/**
 * Dọn dẹp hằng ngày (03:00) — tránh thư mục uploads/shadowing phình to vô hạn:
 * <ol>
 *   <li>Xóa mọi attempt cũ hơn retention-days (kèm file).</li>
 *   <li>Mỗi cặp (user, câu) chỉ giữ keep-per-sentence bản mới nhất (kèm file phần đuôi).</li>
 * </ol>
 */
@Component
@org.springframework.boot.autoconfigure.condition.ConditionalOnProperty(name = "app.shadowing.cleanup-enabled", havingValue = "true", matchIfMissing = true)
@FieldDefaults(makeFinal = true, level = AccessLevel.PRIVATE)
@Slf4j
public class ShadowingCleanupScheduler {

    ShadowingAttemptRepository attemptRepository;
    ShadowingFileStorage storage;
    int retentionDays;
    int keepPerSentence;

    public ShadowingCleanupScheduler(
            ShadowingAttemptRepository attemptRepository,
            ShadowingFileStorage storage,
            @Value("${app.shadowing.retention-days:30}") int retentionDays,
            @Value("${app.shadowing.keep-per-sentence:10}") int keepPerSentence) {
        this.attemptRepository = attemptRepository;
        this.storage = storage;
        this.retentionDays = retentionDays;
        this.keepPerSentence = keepPerSentence;
    }

    @Scheduled(cron = "0 0 3 * * *")
    @Transactional("shadowingTransactions")
    public void cleanup() {
        int removed = 0;

        // 1. Quá hạn retention.
        Instant cutoff = Instant.now().minus(Duration.ofDays(retentionDays));
        List<Long> expired = attemptRepository.findByCreatedAtBefore(cutoff).stream()
                .map(a -> {
                    deleteFiles(a.getAudioUrl());
                    return a.getId();
                })
                .toList();
        if (!expired.isEmpty()) {
            attemptRepository.deleteAllByIdIn(expired);
            removed += expired.size();
        }

        // 2. Giữ K bản mới nhất mỗi (user, sentence).
        List<Long> beyond = attemptRepository.findIdsBeyondNewestPerSentence(keepPerSentence);
        if (!beyond.isEmpty()) {
            attemptRepository.findAllById(beyond).forEach(a -> deleteFiles(a.getAudioUrl()));
            attemptRepository.deleteAllByIdIn(beyond);
            removed += beyond.size();
        }

        if (removed > 0) {
            log.info("Cleanup shadowing: đã xóa {} attempt (retention {} ngày, giữ {} bản/câu)",
                    removed, retentionDays, keepPerSentence);
        }
    }

    private void deleteFiles(String audioUrl) {
        if (audioUrl == null || audioUrl.isBlank()) {
            return;
        }
        String name = audioUrl.substring(audioUrl.lastIndexOf('/') + 1);
        storage.delete(name);
        int dot = name.lastIndexOf('.');
        if (dot > 0) {
            String base = name.substring(0, dot);
            storage.delete(base + ".mp3");
            storage.delete(base + ".webm");
            storage.delete(base + ".m4a");
        }
    }
}
