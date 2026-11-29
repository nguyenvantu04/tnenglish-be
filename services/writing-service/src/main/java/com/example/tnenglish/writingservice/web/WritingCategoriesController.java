package com.example.tnenglish.writingservice.web;
import com.example.tnenglish.common.topics.ModuleTopicController;
import com.example.tnenglish.writingservice.catalog.WritingCatalog;
import org.springframework.web.bind.annotation.*;
@RestController
@RequestMapping("/writing/admin/categories")
public class WritingCategoriesController extends ModuleTopicController {
 public WritingCategoriesController(WritingCatalog catalog){super(catalog.topics);}
}
