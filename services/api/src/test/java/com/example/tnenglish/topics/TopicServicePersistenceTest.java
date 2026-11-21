package com.example.tnenglish.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import java.util.List;
import static org.assertj.core.api.Assertions.*;

@SpringBootTest(properties = {
    "spring.datasource.url=jdbc:h2:mem:topics_owner;MODE=MSSQLServer;DB_CLOSE_DELAY=-1;DATABASE_TO_UPPER=false",
    "spring.datasource.driver-class-name=org.h2.Driver", "spring.datasource.username=sa", "spring.datasource.password=",
    "spring.jpa.hibernate.ddl-auto=create-drop", "app.init-admin.enabled=false",
    "jwt.secret-key=test-secret-key-test-secret-key-test-secret-key-test-secret-key"
})
@Transactional
class TopicServicePersistenceTest {
    @Autowired TopicService topics;
    @Autowired JdbcTemplate jdbc;
    @BeforeEach void revision() { jdbc.update("insert into topic_revision(id,revision) values (1,0)"); }
    @Test void stableIdentityLifecycleRevisionAndAuditWithoutChangingCategories() {
        long categories = jdbc.queryForObject("select count(*) from categories", Long.class);
        var created = topics.create(new TopicService.Draft("Du lịch", "Travel", "Travel content", 0L), "admin");
        assertThat(created.active()).isTrue(); assertThat(created.version()).isZero();
        assertThat(created.slug()).startsWith("du-lich-");
        var edited = topics.update(created.id(), new TopicService.Draft("Du lịch mới", "Travel", null, created.version()), "admin");
        assertThat(edited.slug()).isEqualTo(created.slug()); assertThat(edited.version()).isEqualTo(1);
        assertThatThrownBy(() -> topics.update(created.id(), new TopicService.Draft("Stale", null, null, 0L), "admin"))
            .isInstanceOf(ResponseStatusException.class);
        // Rejected writes do not mutate state. Retired rows remain in the full snapshot.
        var retired = topics.status(created.id(), new TopicService.Status(false, edited.version()), "admin");
        assertThat(retired.active()).isFalse();
        TopicSnapshot snapshot = topics.snapshot(); snapshot.validate();
        assertThat(snapshot.revision()).isEqualTo(3);
        assertThat(snapshot.topics()).containsExactly(retired);
        assertThatThrownBy(() -> topics.validate(List.of(created.id()))).isInstanceOf(ResponseStatusException.class);
        assertThat(jdbc.queryForObject("select count(*) from topic_audit", Long.class)).isEqualTo(3);
        assertThat(jdbc.queryForObject("select count(*) from categories", Long.class)).isEqualTo(categories);
    }
    @Test void rejectsDuplicateNamesUnknownIdsAndNullIds() {
        topics.create(new TopicService.Draft("Work", null, null, 0L), "admin");
        assertThatThrownBy(() -> topics.create(new TopicService.Draft("work", null, null, 0L), "admin"))
            .isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> topics.validate(List.of(999L))).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> topics.validate(java.util.Arrays.asList((Long)null))).isInstanceOf(ResponseStatusException.class);
        assertThat(topics.validate(List.of())).isEmpty();
    }
}
