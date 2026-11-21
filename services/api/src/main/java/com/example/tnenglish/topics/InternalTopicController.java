package com.example.tnenglish.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.List;

/** Only reachable directly on the service port; the gateway blocks /internal. */
@RestController
@RequestMapping("/internal/topics")
public class InternalTopicController {
    private final TopicService topics;
    private final String token;
    public InternalTopicController(TopicService topics, @Value("${app.topics.internal-token:}") String token) {
        this.topics = topics; this.token = token;
    }
    @GetMapping("/snapshot")
    public TopicSnapshot snapshot(@RequestHeader(value = "X-Internal-Token", required = false) String presented) {
        authorize(presented);
        return topics.snapshot();
    }
    @PostMapping("/validate")
    public List<TopicSnapshot.Topic> validate(@RequestHeader(value = "X-Internal-Token", required = false) String presented,
                                             @RequestBody List<Long> ids) {
        authorize(presented);
        return topics.validate(ids);
    }
    private void authorize(String presented) {
        if (token.isBlank() || presented == null || !MessageDigest.isEqual(token.getBytes(StandardCharsets.UTF_8),
                presented.getBytes(StandardCharsets.UTF_8))) throw new ResponseStatusException(HttpStatus.FORBIDDEN);
    }
}
