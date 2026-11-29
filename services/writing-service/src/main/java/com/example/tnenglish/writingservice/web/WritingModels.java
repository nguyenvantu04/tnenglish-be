package com.example.tnenglish.writingservice.web;
import java.util.*;
import com.fasterxml.jackson.databind.JsonNode;
public final class WritingModels {
 private WritingModels(){}
 public record Copy(String vi,String en){}
 public record Point(String id,String text){}
 public record Document(String title,String level,String type,Long categoryId,Copy summary,String prompt,String recipient,String purpose,List<Point> points,int min,int max,int minutes,List<Copy> checklist,String rights,String editorialNotes,String rubricVersion){}
 public record PublicTask(UUID id,UUID versionId,int versionNumber,String lifecycle,boolean blocked,Document document,UUID activeWorkId,long revision){}
 public record AdminTask(UUID id,String lifecycle,boolean blocked,long revision,UUID versionId,long draftRevision,boolean hasDraft,Document document){}
 public record Page<T>(List<T> items,int page,int size,long totalElements,int totalPages){}
 public record Start(UUID expectedPublishedVersionId){}
 public record Restart(UUID expectedWorkId,long expectedRevision,UUID expectedPublishedVersionId){}
 public record Mutation(long expectedRevision,String reason,UUID sourceSubmissionId,UUID expectedEvaluationId){}
 public record Draft(long expectedRevision,String text,String policyVersion){}
 public record SaveDocument(long expectedRevision,long expectedDraftRevision,Document document){}
 public record Receipt(UUID id,long revision,String status,UUID submissionId){}
 public record Segment(String id,String text,int start,int end){}
 public record Evaluation(UUID id,int sequence,String state,String errorCode,String usageState,JsonNode report,Integer score){}
 public record Submission(UUID id,int sequence,String text,int wordCount,String at,List<Segment> segments,Evaluation evaluation){}
 public record Work(UUID id,UUID lessonId,UUID versionId,int versionNumber,String lifecycle,String mode,UUID activeEditRef,long revision,String draft,String updatedAt,boolean blocked,boolean newVersion,Document document,List<Submission> submissions){}
}
