package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.dto.request.DictationLessonAutoCreateRequest;
import com.example.tnenglish.listening.dto.request.DictationLessonManualCreateRequest;
import com.example.tnenglish.listening.dto.response.DictationLessonResponse;
import com.example.tnenglish.listening.enums.Level;
import com.example.tnenglish.listening.service.DictationService;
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
    @jakarta.persistence.PersistenceContext(unitName = "listening") private jakarta.persistence.EntityManager em;
    public DictationModuleLessonCreator(DictationService lessons,DictationModuleTopics topics,@org.springframework.beans.factory.annotation.Qualifier("dictationJdbc") JdbcTemplate jdbc){this.lessons=lessons;this.topics=topics;this.jdbc=jdbc;}
    @Transactional("dictationTransactions")
    public DictationLessonResponse youtube(DictationLessonAutoCreateRequest draft,Long topicId){
        validate(topicId);
        var result=lessons.createFromSubtitles(draft);
        assign(result.id(),topicId);
        return result;
    }
    @Transactional("dictationTransactions")
    public DictationLessonResponse audio(MultipartFile file,String title,Level level,Long legacyCategoryId,Long topicId){
        validate(topicId);
        var result=lessons.createFromAudio(file,title,level,legacyCategoryId);
        assign(result.id(),topicId);
        return result;
    }
    @Transactional("dictationTransactions")
    public DictationLessonResponse manual(DictationLessonManualCreateRequest draft,Long topicId){
        validate(topicId);
        var result=lessons.createManual(draft);
        assign(result.id(),topicId);
        return result;
    }
    private void validate(Long topicId){if(topicId!=null)topics.store().validate(List.of(topicId));}
    private void assign(long id,Long topicId){em.flush();if(topicId!=null)jdbc.update("INSERT dictation.dictation_lesson_topics(lesson_id,topic_id,version) VALUES(?,?,0)",id,topicId);}
}
