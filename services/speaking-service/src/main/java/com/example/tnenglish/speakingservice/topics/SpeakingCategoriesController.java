package com.example.tnenglish.speakingservice.topics;

import com.example.tnenglish.common.topics.ModuleTopicController;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.security.core.Authentication;
import com.example.tnenglish.speakingservice.security.SpeakingUser;
import com.example.tnenglish.speakingservice.security.SpeakingPermission;

@RestController
@RequestMapping("/admin/speaking/categories")
public class SpeakingCategoriesController extends ModuleTopicController {
    private final SpeakingUser users;
    public SpeakingCategoriesController(SpeakingModuleTopics topics, SpeakingUser users) {
        super(topics.store());
        this.users = users;
    }
    @Override protected void authorize(Authentication auth) { users.requirePermission(SpeakingPermission.CONTENT_WRITE); }
}
