package com.example.tnenglish.literacy.controller;

import com.example.tnenglish.literacy.repository.ReadingStore;

import com.example.tnenglish.common.topics.ModuleTopicController;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Category endpoints deliberately retain the shared expectedVersion contract. */
@RestController
@RequestMapping("/reading/admin/categories")
public class ReadingCategoriesController extends ModuleTopicController {
    public ReadingCategoriesController(ReadingStore store){super(store.topics);}
}
