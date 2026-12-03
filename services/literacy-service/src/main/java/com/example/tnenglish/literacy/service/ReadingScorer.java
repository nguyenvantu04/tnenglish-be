package com.example.tnenglish.literacy.service;

import com.example.tnenglish.literacy.dto.ReadingModels;
import com.example.tnenglish.literacy.exception.ReadingFailure;

import org.springframework.stereotype.Component;
import java.text.Normalizer;
import java.util.*;
import static com.example.tnenglish.literacy.dto.ReadingModels.*;

@Component
public class ReadingScorer {
    public static final String NORMALIZER = "EXACT_NORMALIZED_V1";
    public static String normalize(String raw) {
        String text = Normalizer.normalize(raw == null ? "" : raw,Normalizer.Form.NFKC)
                .replace('\u2018','\'').replace('\u2019','\'').replace('\u02bc','\'')
                .replaceAll("[\u2010-\u2015\u2212]","-").replaceAll("[\\s\\p{Z}]+"," ").trim().toLowerCase(Locale.ROOT);
        return text.replaceFirst("[.,?!]$", "").trim();
    }
    public static int wordCount(String raw) { String text=normalize(raw); return text.isBlank()?0:text.split(" ").length; }
    public List<Answer> canonical(Content content,List<Answer> input) {
        if (input==null || input.size()>40) throw new ReadingFailure(422,"READING_INVALID_ANSWER_REFERENCE");
        Map<String,Answer> supplied=new HashMap<>();
        for (Answer answer:input) {
            if (answer==null || answer.slotId()==null || supplied.putIfAbsent(answer.slotId(),answer)!=null)
                throw new ReadingFailure(422,"READING_INVALID_ANSWER_REFERENCE");
        }
        List<Answer> result=new ArrayList<>();
        for (Group group:content.groups()) {
            Set<String> used=new HashSet<>();
            for (Slot slot:group.slots()) {
                Answer a=supplied.remove(slot.id());
                if(a==null) a=new Answer(slot.id(),group.type(),null,null,null,false);
                if(a.type()!=group.type() || (a.text()!=null && a.text().length()>300))
                    throw new ReadingFailure(422,"READING_INVALID_ANSWER_REFERENCE");
                boolean choice=group.type()==QuestionType.SINGLE_CHOICE || group.type()==QuestionType.MATCHING_HEADINGS;
                boolean tf=group.type()==QuestionType.TRUE_FALSE_NOT_GIVEN;
                String option=blank(a.optionId()),value=blank(a.value()),text=blank(a.text());
                if(choice) {
                    if(value!=null || text!=null || (option!=null && group.options().stream().noneMatch(o->o.id().equals(option))))
                        throw new ReadingFailure(422,"READING_INVALID_ANSWER_REFERENCE");
                    if(group.type()==QuestionType.MATCHING_HEADINGS && !group.allowReuse() && option!=null && !used.add(option))
                        throw new ReadingFailure(422,"READING_DUPLICATE_HEADING");
                } else if(tf) {
                    if(option!=null || text!=null || (value!=null && !Set.of("TRUE","FALSE","NOT_GIVEN").contains(value)))
                        throw new ReadingFailure(422,"READING_INVALID_ANSWER_REFERENCE");
                } else if(option!=null || value!=null) throw new ReadingFailure(422,"READING_INVALID_ANSWER_REFERENCE");
                result.add(new Answer(slot.id(),group.type(),option,value,text,a.reviewFlag()));
            }
        }
        if(!supplied.isEmpty()) throw new ReadingFailure(422,"READING_INVALID_ANSWER_REFERENCE");
        return result;
    }
    public List<Result> grade(Draft draft,List<Answer> input) {
        List<Answer> answers=canonical(draft.content(),input);
        Map<String,Key> keys=new HashMap<>(); draft.key().forEach(k->keys.put(k.slotId(),k));
        Map<String,Answer> byId=new HashMap<>(); answers.forEach(a->byId.put(a.slotId(),a));
        List<Result> result=new ArrayList<>();
        for(Group group:draft.content().groups()) for(Slot slot:group.slots()) {
            Answer answer=byId.get(slot.id()); Key key=keys.get(slot.id());
            boolean answered=isAnswered(answer),correct=false; String reason="UNANSWERED";
            if(answered) {
                correct=switch(group.type()) {
                    case SINGLE_CHOICE,MATCHING_HEADINGS -> Objects.equals(answer.optionId(),key.optionId());
                    case TRUE_FALSE_NOT_GIVEN -> Objects.equals(answer.value(),key.value());
                    case GAP_FILL,SHORT_ANSWER -> wordCount(answer.text())<=slot.maxWords() &&
                            key.acceptedAnswers().stream().map(ReadingScorer::normalize).anyMatch(normalize(answer.text())::equals);
                };
                reason=correct?"CORRECT":((group.type()==QuestionType.GAP_FILL || group.type()==QuestionType.SHORT_ANSWER)
                        && wordCount(answer.text())>slot.maxWords()?"WORD_LIMIT":"INCORRECT");
            }
            result.add(new Result(slot.id(),group.type(),slot.skill(),answer,correct,reason,correct?1:0,key));
        }
        return result;
    }
    public static boolean isAnswered(Answer a) { return blank(a.optionId())!=null || blank(a.value())!=null || blank(a.text())!=null; }
    private static String blank(String text) { return text==null || text.isBlank()?null:text.strip(); }
}
