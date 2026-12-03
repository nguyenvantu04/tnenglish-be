package com.example.tnenglish.literacy.service;

import com.example.tnenglish.literacy.dto.ReadingModels;
import com.example.tnenglish.literacy.exception.ReadingFailure;

import org.springframework.stereotype.Component;
import java.util.*;
import java.util.regex.Pattern;
import static com.example.tnenglish.literacy.dto.ReadingModels.*;

@Component
public class ReadingDraftValidator {
    private static final Set<String> SKILLS=Set.of("MAIN_IDEA","DETAIL","INFERENCE","VOCAB_IN_CONTEXT","AUTHOR_PURPOSE");
    private static final Pattern ID=Pattern.compile("[A-Za-z0-9_-]{1,100}");
    public Validation validate(Draft draft,boolean publish) {
        List<FieldError> errors=new ArrayList<>();
        if(draft==null || draft.metadata()==null || draft.content()==null || draft.key()==null) {
            return new Validation(false,0,0,List.of(new FieldError("document","REQUIRED")));
        }
        Metadata meta=draft.metadata(); Content content=draft.content();
        size(errors,"metadata.title",meta.title(),200,publish);
        size(errors,"metadata.summaryVi",meta.summaryVi(),500,false); size(errors,"metadata.summaryEn",meta.summaryEn(),500,false);
        if(!Set.of("A1","A2","B1","B2").contains(Objects.toString(meta.level(),""))) add(errors,"metadata.level","INVALID");
        if(publish && meta.categoryId()==null) add(errors,"metadata.categoryId","REQUIRED");
        size(errors,"metadata.format",meta.format(),50,publish);
        if(meta.suggestedMinutes()!=null && (meta.suggestedMinutes()<1 || meta.suggestedMinutes()>120)) add(errors,"metadata.suggestedMinutes","RANGE");
        Provenance p=meta.provenance();
        if(publish && (p==null || !p.rightsConfirmed())) add(errors,"metadata.provenance","RIGHTS_REQUIRED");
        if(p!=null) {
            size(errors,"metadata.provenance.sourceName",p.sourceName(),200,publish);
            size(errors,"metadata.provenance.author",p.author(),200,false);
            size(errors,"metadata.provenance.attribution",p.attribution(),2000,publish);
            size(errors,"metadata.provenance.license",p.license(),500,publish);
            size(errors,"metadata.provenance.levelBasis",p.levelBasis(),500,publish);
            size(errors,"metadata.provenance.questionAuthor",p.questionAuthor(),200,publish);
            url(errors,"metadata.provenance.sourceUrl",p.sourceUrl(),publish); url(errors,"metadata.provenance.rightsUrl",p.rightsUrl(),publish);
        }
        if(content.paragraphs()==null || content.groups()==null) return new Validation(false,0,0,List.of(new FieldError("content","REQUIRED")));
        if(content.paragraphs().size()>30 || (publish && content.paragraphs().isEmpty())) add(errors,"content.paragraphs","RANGE");
        if(content.groups().size()>10 || (publish && content.groups().isEmpty())) add(errors,"content.groups","RANGE");
        Set<String> ids=new HashSet<>(),paragraphIds=new HashSet<>(); int words=0,slots=0;
        for(int i=0;i<content.paragraphs().size();i++) {
            Paragraph paragraph=content.paragraphs().get(i); String path="content.paragraphs["+i+"]";
            if(paragraph==null) { add(errors,path,"REQUIRED");continue; }
            id(errors,path+".id",paragraph.id(),ids); paragraphIds.add(paragraph.id());
            size(errors,path+".text",paragraph.text(),8000,publish); words+=ReadingScorer.wordCount(paragraph.text());
        }
        Map<String,Key> keys=new HashMap<>();
        for(Key key:draft.key()) {
            if(key==null || key.slotId()==null || keys.putIfAbsent(key.slotId(),key)!=null) { add(errors,"key","DUPLICATE_OR_MISSING");continue; }
            size(errors,"key."+key.slotId()+".explanationVi",key.explanationVi(),2000,publish);
            size(errors,"key."+key.slotId()+".explanationEn",key.explanationEn(),2000,false);
            if(key.evidenceParagraphIds()!=null && (key.evidenceParagraphIds().size()>30 || !paragraphIds.containsAll(key.evidenceParagraphIds()))) add(errors,"key."+key.slotId()+".evidence","REFERENCE");
            if(publish && (key.evidenceParagraphIds()==null || key.evidenceParagraphIds().isEmpty()) && (key.noEvidenceReason()==null || key.noEvidenceReason().isBlank())) add(errors,"key."+key.slotId()+".noEvidenceReason","REQUIRED");
            size(errors,"key."+key.slotId()+".noEvidenceReason",key.noEvidenceReason(),1000,false);
        }
        Set<String> slotIds=new HashSet<>();
        for(int gi=0;gi<content.groups().size();gi++) {
            Group group=content.groups().get(gi); String path="content.groups["+gi+"]";
            if(group==null || group.type()==null || group.slots()==null || group.options()==null || group.wordBank()==null) { add(errors,path,"STRUCTURE");continue; }
            id(errors,path+".id",group.id(),ids); size(errors,path+".instructionVi",group.instructionVi(),1000,publish);
            size(errors,path+".instructionEn",group.instructionEn(),1000,false); size(errors,path+".prompt",group.prompt(),8000,false);
            if(group.slots().size()>40 || (publish && group.slots().isEmpty())) add(errors,path+".slots","RANGE");
            if(group.options().size()>50 || group.wordBank().size()>50) add(errors,path,"RANGE");
            Set<String> options=new HashSet<>();
            for(Option option:group.options()) {
                if(option==null) {add(errors,path+".options","STRUCTURE");continue;}
                id(errors,path+".options.id",option.id(),ids);options.add(option.id());size(errors,path+".options.text",option.text(),500,publish);
            }
            for(String word:group.wordBank()) size(errors,path+".wordBank",word,300,true);
            if(publish && group.type()==QuestionType.SINGLE_CHOICE && (options.size()<3 || options.size()>4 || group.slots().size()!=1)) add(errors,path+".options","MCQ_OPTIONS");
            if(publish && group.type()==QuestionType.MATCHING_HEADINGS && options.size()<=group.slots().size()) add(errors,path+".options","DISTRACTOR_REQUIRED");
            Set<String> assigned=new HashSet<>(),matchedParagraphs=new HashSet<>(),groupSlots=new HashSet<>();
            for(int si=0;si<group.slots().size();si++) {
                Slot slot=group.slots().get(si);String sp=path+".slots["+si+"]";
                if(slot==null){add(errors,sp,"STRUCTURE");continue;}
                id(errors,sp+".id",slot.id(),ids);slotIds.add(slot.id());groupSlots.add(slot.id());slots++;
                size(errors,sp+".prompt",slot.prompt(),1000,publish && group.type()!=QuestionType.GAP_FILL && group.type()!=QuestionType.MATCHING_HEADINGS);
                if(publish && !SKILLS.contains(Objects.toString(slot.skill(),""))) add(errors,sp+".skill","REQUIRED");
                if(slot.paragraphId()!=null && !paragraphIds.contains(slot.paragraphId())) add(errors,sp+".paragraphId","REFERENCE");
                boolean text=group.type()==QuestionType.GAP_FILL || group.type()==QuestionType.SHORT_ANSWER;
                if(text && (slot.maxWords()==null || slot.maxWords()<1 || slot.maxWords()>5)) add(errors,sp+".maxWords","RANGE");
                if(group.type()==QuestionType.MATCHING_HEADINGS && (slot.paragraphId()==null || !matchedParagraphs.add(slot.paragraphId()))) add(errors,sp+".paragraphId","REFERENCE");
                Key key=keys.get(slot.id());if(key==null){if(publish)add(errors,sp+".key","REQUIRED");continue;}
                if(text) {
                    List<String> accepted=key.acceptedAnswers();
                    if(accepted==null || accepted.size()>30 || (publish && accepted.isEmpty())) add(errors,sp+".acceptedAnswers","RANGE");
                    else {
                        Set<String> normalized=new HashSet<>();
                        for(String alias:accepted) {
                            size(errors,sp+".acceptedAnswers",alias,300,true);
                            if(!normalized.add(ReadingScorer.normalize(alias))) add(errors,sp+".acceptedAnswers","DUPLICATE");
                            if(slot.maxWords()!=null && ReadingScorer.wordCount(alias)>slot.maxWords()) add(errors,sp+".acceptedAnswers","WORD_LIMIT");
                        }
                        if(publish && !group.wordBank().isEmpty() && accepted.stream().noneMatch(a->group.wordBank().stream().anyMatch(w->ReadingScorer.normalize(w).equals(ReadingScorer.normalize(a))))) add(errors,sp+".wordBank","ANSWER_MISSING");
                    }
                } else if(group.type()==QuestionType.TRUE_FALSE_NOT_GIVEN) {
                    if(publish && !Set.of("TRUE","FALSE","NOT_GIVEN").contains(Objects.toString(key.value(),""))) add(errors,sp+".value","INVALID");
                    if("NOT_GIVEN".equals(key.value()) && key.evidenceParagraphIds()!=null && !key.evidenceParagraphIds().isEmpty()) add(errors,sp+".evidence","NOT_GIVEN_NO_EVIDENCE");
                } else if(publish) {
                    if(!options.contains(key.optionId())) add(errors,sp+".optionId","REFERENCE");
                    if(group.type()==QuestionType.MATCHING_HEADINGS && !group.allowReuse() && !assigned.add(key.optionId())) add(errors,sp+".optionId","DUPLICATE");
                }
            }
            if(group.type()==QuestionType.GAP_FILL) {
                var matcher=Pattern.compile("\\{\\{blank:([A-Za-z0-9_-]+)}}").matcher(Objects.toString(group.prompt(),""));
                Set<String> tokens=new HashSet<>();
                while(matcher.find()) if(!tokens.add(matcher.group(1))) add(errors,path+".prompt","DUPLICATE_BLANK");
                if(!tokens.equals(groupSlots)) add(errors,path+".prompt","BLANK_REFERENCE");
            }
        }
        if(!slotIds.containsAll(keys.keySet())) add(errors,"key","ORPHAN");
        if(slots>40 || (publish && slots<1)) add(errors,"content.groups","SLOT_RANGE");
        if(publish && (words<30 || words>5000)) add(errors,"content.paragraphs","WORD_RANGE");
        return new Validation(errors.isEmpty(),words,slots,List.copyOf(errors));
    }
    public Validation require(Draft draft,boolean publish) {
        Validation result=validate(draft,publish);
        if(!result.valid()) throw new ReadingFailure(422,"READING_DRAFT_INVALID",result.fieldErrors());
        return result;
    }
    private static void id(List<FieldError> e,String path,String id,Set<String> ids) {if(id==null || !ID.matcher(id).matches() || !ids.add(id))add(e,path,"ID_INVALID_OR_DUPLICATE");}
    private static void size(List<FieldError> e,String path,String value,int max,boolean required) {if((required && (value==null || value.isBlank())) || (value!=null && value.length()>max))add(e,path,"REQUIRED_OR_TOO_LONG");}
    private static void url(List<FieldError> e,String path,String value,boolean required) {
        size(e,path,value,2000,required);if(value==null || value.isBlank())return;
        try{var uri=java.net.URI.create(value);if(!Set.of("http","https").contains(uri.getScheme()) || uri.getHost()==null) add(e,path,"URL_INVALID");}catch(IllegalArgumentException ex){add(e,path,"URL_INVALID");}
    }
    private static void add(List<FieldError> errors,String path,String code){errors.add(new FieldError(path,code));}
}
