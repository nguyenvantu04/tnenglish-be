package com.example.tnenglish.listening.controller;

import com.example.tnenglish.listening.service.ShadowingModuleTopics;

import com.example.tnenglish.common.topics.ModuleTopicController;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/shadowing/admin/categories")
public class ShadowingCategoriesController extends ModuleTopicController {
    public ShadowingCategoriesController(ShadowingModuleTopics topics) {
        super(topics.store());
    }
}
