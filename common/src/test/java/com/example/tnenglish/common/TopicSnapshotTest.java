package com.example.tnenglish.common;

import com.example.tnenglish.common.topics.TopicSnapshot;
import com.example.tnenglish.common.topics.TopicOwnerClient;
import org.junit.jupiter.api.Test;
import java.util.List;
import static org.assertj.core.api.Assertions.*;

class TopicSnapshotTest {
    private TopicSnapshot.Topic topic(long id) { return new TopicSnapshot.Topic(id,"Travel",null,"travel",null,true,0); }
    @Test void validatesRevisionSchemaAndUniqueIds() {
        new TopicSnapshot(1,0,List.of()).validate();
        new TopicSnapshot(1,1,List.of(topic(1))).validate();
        for (var invalid : List.of(new TopicSnapshot(2,1,List.of()), new TopicSnapshot(1,-1,List.of()),
                new TopicSnapshot(1,1,List.of(topic(0))), new TopicSnapshot(1,1,List.of(topic(1),topic(1)))))
            assertThatThrownBy(invalid::validate).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> new TopicSnapshot(1,1,null).validate()).isInstanceOf(IllegalArgumentException.class);
    }
    @Test void blankTokenFailsClosedWithoutNetworkCall() {
        var client = new TopicOwnerClient("http://127.0.0.1:1", "");
        assertThatThrownBy(client::snapshot).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
        assertThatThrownBy(() -> client.validate(List.of(1L))).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
    }
}
