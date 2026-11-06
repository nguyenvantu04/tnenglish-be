package com.example.tnenglish.vocabularyservice;

import com.example.tnenglish.vocabularyservice.integration.events.ReviewAcceptedEventV1;
import com.example.tnenglish.vocabularyservice.learning.SchedulerVersions;
import com.example.tnenglish.vocabularyservice.media.MediaUrlPolicy;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class VocabularyBoundaryTest {
    @Test
    void moduleDoesNotImportApiEntitiesOrPretendRabbitHelperIsOutbox() throws Exception {
        Path root = Path.of("src/main/java");
        try (Stream<Path> files = Files.walk(root)) {
            List<String> violations = files
                    .filter(path -> path.toString().endsWith(".java"))
                    .flatMap(path -> violationsIn(path).stream())
                    .toList();
            assertThat(violations).isEmpty();
        }
        String pom = Files.readString(Path.of("pom.xml"));
        assertThat(pom).doesNotContain("tnenglish-api");
    }

    @Test
    void reviewEventContractOmitsContentAndKeepsLegacySchedulerName() throws Exception {
        ReviewAcceptedEventV1 event = new ReviewAcceptedEventV1(
                UUID.fromString("647bf80c-827e-481a-8cd8-ebf9b092c7c2"),
                ReviewAcceptedEventV1.TYPE,
                1,
                Instant.parse("2026-11-01T10:00:00Z"),
                "user-1",
                "progress-1",
                4,
                new ReviewAcceptedEventV1.Payload(
                        UUID.fromString("ad20f212-3e5f-40a2-98af-06ecf78571f5"),
                        42,
                        "SRS",
                        "GOOD",
                        true,
                        SchedulerVersions.LEGACY_SM2));
        String json = new ObjectMapper().findAndRegisterModules().writeValueAsString(event);
        assertThat(json).contains("vocabulary.review-accepted.v1");
        assertThat(json).doesNotContain("meaning", "answer", "word");
        assertThatThrownBy(() -> new ReviewAcceptedEventV1(
                UUID.randomUUID(), "other", 1, Instant.EPOCH, "u", "a", 1,
                new ReviewAcceptedEventV1.Payload(UUID.randomUUID(), 1, "SRS", "GOOD", false, "TN_SRS_V2")))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void mediaPolicyRejectsTraversalAndRemoteFetchShape() {
        MediaUrlPolicy policy = new MediaUrlPolicy();
        assertThatThrownBy(() -> policy.requireSafeAssetId("../uploads/secret"))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
        assertThatThrownBy(() -> policy.requireSafeAssetId("https://evil.example/file"))
                .isInstanceOf(com.example.tnenglish.common.exception.AppException.class);
        policy.requireSafeAssetId("clip_01.mp3");
    }

    private static java.util.List<String> violationsIn(Path path) {
        try {
            String text = Files.readString(path);
            java.util.List<String> hits = new java.util.ArrayList<>();
            if (text.contains("import com.example.tnenglish.entity")
                    || text.contains("import com.example.tnenglish.repository")
                    || text.contains("import com.example.tnenglish.service")
                    || text.contains("import com.example.tnenglish.common.rabbit")) {
                hits.add(path.toString());
            }
            return hits;
        } catch (Exception ex) {
            return java.util.List.of(path + " unreadable");
        }
    }
}
