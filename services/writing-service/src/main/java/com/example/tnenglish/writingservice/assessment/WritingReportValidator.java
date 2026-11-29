package com.example.tnenglish.writingservice.assessment;

import com.example.tnenglish.writingservice.web.WritingFailure;
import com.example.tnenglish.writingservice.web.WritingModels.*;
import com.fasterxml.jackson.databind.*;
import com.fasterxml.jackson.databind.node.*;
import org.springframework.stereotype.Component;
import java.util.*;

/** The model supplies claims, never trusted offsets, HTML or a total score. */
@Component
public class WritingReportValidator {
    private final ObjectMapper json;
    public WritingReportValidator(ObjectMapper json){this.json=json;}
    public record Validated(ObjectNode report,String outcome,Integer task,Integer organisation,Integer vocabulary,Integer grammar,Integer score){}
    private static final List<String> CRITERIA=List.of("TASK","ORGANISATION","VOCABULARY","GRAMMAR");
    public Validated validate(String raw,Document task,List<Segment> segments){
        try {
            JsonNode root=json.readTree(raw);
            if(!root.isObject()||!"WRITING_REPORT_V1".equals(string(root,"schemaVersion",30))||!Set.of("SCORED","NOT_ASSESSABLE").contains(root.path("outcome").asText()))throw invalid();
            String outcome=root.path("outcome").asText();
            ObjectNode report=json.createObjectNode();report.put("schemaVersion","WRITING_REPORT_V1");report.put("outcome",outcome);
            report.set("summary",copy(root.path("summary"),1200));
            if("NOT_ASSESSABLE".equals(outcome)){
                String reason=string(root,"reason",40);if(!Set.of("INSUFFICIENT_ENGLISH","INSUFFICIENT_EVIDENCE","UNREADABLE").contains(reason))throw invalid();
                if(root.has("criteria")&&!root.path("criteria").isEmpty())throw invalid();
                report.put("reason",reason);report.putArray("criteria");report.putArray("strengths");report.putArray("priorities");report.putArray("suggestions");report.putArray("contentCoverage");return new Validated(report,outcome,null,null,null,null,null);
            }
            JsonNode criteria=root.path("criteria");if(!criteria.isArray()||criteria.size()!=4)throw invalid();
            var codes=new HashSet<String>();var scores=new HashMap<String,Integer>();ArrayNode validated=report.putArray("criteria");
            for(JsonNode c:criteria){String code=string(c,"code",30);JsonNode score=c.path("score");if(!CRITERIA.contains(code)||!codes.add(code)||!score.isIntegralNumber()||!score.canConvertToInt()||score.intValue()<0||score.intValue()>5)throw invalid();scores.put(code,score.intValue());var out=validated.addObject();out.put("code",code);out.put("score",score.intValue());out.set("feedback",copy(c.path("feedback"),900));}
            report.set("strengths",copies(root.path("strengths"),2));report.set("priorities",copies(root.path("priorities"),3));
            JsonNode coverage=root.path("contentCoverage");if(!coverage.isArray()||coverage.size()!=task.points().size())throw invalid();
            var pointIds=new HashSet<String>();task.points().forEach(p->pointIds.add(p.id()));ArrayNode covered=report.putArray("contentCoverage");
            for(JsonNode c:coverage){String id=string(c,"contentPointId",40),state=string(c,"status",20);if(!pointIds.remove(id)||!Set.of("COVERED","PARTIAL","MISSING").contains(state))throw invalid();covered.addObject().put("contentPointId",id).put("status",state);}
            JsonNode suggestions=root.path("suggestions");if(!suggestions.isArray()||suggestions.size()>8)throw invalid();ArrayNode out=report.putArray("suggestions");int rejected=0;
            for(JsonNode s:suggestions){
                String category=string(s,"category",30),kind=string(s,"kind",20),segmentId=string(s,"segmentId",40),quote=string(s,"quote",500),replacement=string(s,"replacement",600);
                if(!Set.of("GRAMMAR","SPELLING","VOCABULARY","ORGANISATION","TASK").contains(category)||!Set.of("ERROR","IMPROVEMENT").contains(kind)||!s.path("occurrence").isIntegralNumber())throw invalid();
                int occurrence=s.path("occurrence").asInt();if(occurrence<1||occurrence>100)throw invalid();ObjectNode reason=copy(s.path("explanation"),900);
                Segment segment=segments.stream().filter(p->p.id().equals(segmentId)).findFirst().orElse(null);int at=-1;
                if(segment!=null){int from=0;for(int i=0;i<occurrence;i++){at=segment.text().indexOf(quote,from);if(at<0)break;from=at+quote.length();}}
                if(segment==null||at<0||!boundary(segment.text(),at)||!boundary(segment.text(),at+quote.length())){rejected++;continue;}
                ObjectNode item=out.addObject();item.put("category",category);item.put("kind",kind);item.put("segmentId",segmentId);item.put("quote",quote);item.put("replacement",replacement);item.set("explanation",reason);item.put("start",segment.start()+at);item.put("end",segment.start()+at+quote.length());
            }
            // A small number of unverified optional anchors is omitted and explicitly disclosed; systemic errors fail.
            if(rejected>2||(rejected>0&&out.isEmpty()))throw invalid();report.put("partial",rejected>0);report.put("omittedSuggestions",rejected);
            int total=CRITERIA.stream().mapToInt(scores::get).sum()*5;
            return new Validated(report,outcome,scores.get("TASK"),scores.get("ORGANISATION"),scores.get("VOCABULARY"),scores.get("GRAMMAR"),total);
        } catch(WritingFailure e){throw e;}catch(Exception e){throw invalid();}
    }
    private boolean boundary(String s,int n){return n==0||n==s.length()||!Character.isLowSurrogate(s.charAt(n))||!Character.isHighSurrogate(s.charAt(n-1));}
    private ArrayNode copies(JsonNode list,int max){if(!list.isArray()||list.size()>max)throw invalid();var out=json.createArrayNode();list.forEach(c->out.add(copy(c,600)));return out;}
    private ObjectNode copy(JsonNode c,int max){ObjectNode out=json.createObjectNode();out.put("vi",string(c,"vi",max));out.put("en",string(c,"en",max));return out;}
    private static String string(JsonNode node,String key,int max){JsonNode n=node.path(key);if(!n.isTextual()||n.textValue().isBlank()||n.textValue().length()>max||n.textValue().indexOf(0)>=0)throw invalid();return n.textValue();}
    private static WritingFailure invalid(){return new WritingFailure(502,"WRITING_INVALID_OUTPUT");}
}
