package com.example.tnenglish.dictationworker.topics;

import com.example.tnenglish.common.topics.ModuleTopicController;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/admin/dictation-lessons/categories")
public class DictationCategoriesController extends ModuleTopicController {
    public DictationCategoriesController(DictationModuleTopics topics) {
        super(topics.store());
    }
}
