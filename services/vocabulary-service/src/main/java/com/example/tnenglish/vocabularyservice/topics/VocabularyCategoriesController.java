package com.example.tnenglish.vocabularyservice.topics;

import com.example.tnenglish.common.topics.ModuleTopicController;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/vocabulary/admin/categories")
public class VocabularyCategoriesController extends ModuleTopicController {
    public VocabularyCategoriesController(VocabularyModuleTopics topics) {
        super(topics.store());
    }
}
