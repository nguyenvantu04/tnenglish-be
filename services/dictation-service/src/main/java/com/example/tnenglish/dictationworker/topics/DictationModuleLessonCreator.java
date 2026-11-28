package com.example.tnenglish.dictationworker.topics;

import com.example.tnenglish.dictationworker.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.dictationworker.dto.request.DictationLessonManualCreateRequest;
import com.example.tnenglish.dictationworker.dto.response.DictationLessonResponse;
import com.example.tnenglish.dictationworker.enums.Level;
import com.example.tnenglish.dictationworker.service.interfaces.DictationService;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import java.util.List;

/** New admin contract uses module topics, never the API-owned legacy series category ID. */
@Service
public class DictationModuleLessonCreator {
    private final DictationService lessons;
    private final DictationModuleTopics topics;
    private final JdbcTemplate jdbc;
    @jakarta.persistence.PersistenceContext private jakarta.persistence.EntityManager em;
    public DictationModuleLessonCreator(DictationService lessons,DictationModuleTopics topics,JdbcTemplate jdbc){this.lessons=lessons;this.topics=topics;this.jdbc=jdbc;}
    @Transactional
    public DictationLessonResponse youtube(DictationLessonAutoCreateRequest draft,Long topicId){
        validate(topicId);
        var result=lessons.createFromSubtitles(draft);
        assign(result.id(),topicId);
        return result;
    }
    @Transactional
    public DictationLessonResponse audio(MultipartFile file,String title,Level level,Long legacyCategoryId,Long topicId){
        validate(topicId);
        var result=lessons.createFromAudio(file,title,level,legacyCategoryId);
        assign(result.id(),topicId);
        return result;
    }
    @Transactional
    public DictationLessonResponse manual(DictationLessonManualCreateRequest draft,Long topicId){
        validate(topicId);
        var result=lessons.createManual(draft);
        assign(result.id(),topicId);
        return result;
    }
    private void validate(Long topicId){if(topicId!=null)topics.store().validate(List.of(topicId));}
    private void assign(long id,Long topicId){em.flush();if(topicId!=null)jdbc.update("INSERT dictation_lesson_topics(lesson_id,topic_id,version) VALUES(?,?,0)",id,topicId);}
}
