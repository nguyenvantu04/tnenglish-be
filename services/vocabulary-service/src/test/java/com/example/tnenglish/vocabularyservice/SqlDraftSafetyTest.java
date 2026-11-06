package com.example.tnenglish.vocabularyservice;

import org.junit.jupiter.api.Test;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class SqlDraftSafetyTest {
    @Test
    void forwardDraftsDoNotDeleteOrDropAndCopyIsInitialOnly() throws Exception {
        String schema = read("019_create_tnenglish_vocabulary_schema.sql");
        String copy = read("021_vocabulary_catalog_copy_gated.sql");
        String sessions = read("022_create_vocabulary_practice_sessions.sql");
        assertThat(executable(schema)).doesNotContain("DELETE FROM").doesNotContain("DROP TABLE");
        assertThat(executable(copy)).doesNotContain("DELETE FROM").doesNotContain("DROP TABLE");
        assertThat(executable(sessions)).doesNotContain("DELETE FROM").doesNotContain("DROP TABLE");
        assertThat(copy.toLowerCase()).contains("resync");
        assertThat(copy).contains("51032");
        assertThat(copy).contains("51032");
        assertThat(schema).contains("023_vocabulary_empty_target_rollback_gated.sql");
        String rollback = read("023_vocabulary_empty_target_rollback_gated.sql");
        assertThat(rollback).contains("EMPTY_TARGET_ROLLBACK_CONFIRMED");
        assertThat(rollback).contains("Không DROP");
        assertThat(executable(rollback)).doesNotContain("DELETE FROM");
    }

    private static String read(String name) throws Exception {
        Path path = Path.of("..", "..", "dbchangelog", name);
        assertThat(path).exists();
        return Files.readString(path);
    }

    private static String executable(String sql) {
        StringBuilder kept = new StringBuilder();
        for (String line : sql.split("\\R")) {
            String trimmed = line.stripLeading();
            if (!trimmed.startsWith("--")) {
                kept.append(line).append('\n');
            }
        }
        return kept.toString().toUpperCase();
    }
}
