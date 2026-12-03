package com.example.tnenglish.listening.controller;

import com.example.tnenglish.listening.dto.PersonalMediaModels;
import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.service.PersonalMediaAlignment;
import com.example.tnenglish.listening.service.PersonalMediaCovers;
import com.example.tnenglish.listening.service.PersonalMediaLibrary;
import com.example.tnenglish.listening.service.PersonalMediaPractice;
import com.example.tnenglish.listening.service.PersonalMediaYoutube;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import com.example.tnenglish.common.dto.ApiResponse;
import org.springframework.core.io.FileSystemResource;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import java.io.IOException;
import java.nio.file.*;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.*;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;
import static com.example.tnenglish.listening.dto.PersonalMediaModels.*;

@RestController
@RequestMapping("/shadowing")
public class PersonalMediaController {
    private final PersonalMediaLibrary library;
    private final PersonalMediaPractice practice;
    private final PersonalMediaDb db;
    private final PersonalMediaFiles files;
    private final PersonalMediaYoutube youtube;
    private final PersonalMediaAlignment alignment;
    private final PersonalMediaCovers covers;
    public PersonalMediaController(PersonalMediaLibrary library,PersonalMediaPractice practice,PersonalMediaDb db,PersonalMediaFiles files,PersonalMediaYoutube youtube,PersonalMediaAlignment alignment,PersonalMediaCovers covers){this.library=library;this.practice=practice;this.db=db;this.files=files;this.youtube=youtube;this.alignment=alignment;this.covers=covers;}
    @GetMapping("/personal")
    public ResponseEntity<?> list(){return data(library.overview());}
    @GetMapping("/personal/{id}")
    public ResponseEntity<?> get(@PathVariable UUID id){return data(library.get(id));}
    @PostMapping(value="/personal",consumes=MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<?> create(@RequestHeader("Idempotency-Key") String key,@RequestParam String title,
            @RequestParam(defaultValue="") String youtubeUrl,@RequestParam(defaultValue="") String subtitles,
            @RequestParam boolean rights,@RequestParam(required=false) MultipartFile file) throws IOException {
        library.premium();if(!rights)throw fail(400,"PERSONAL_RIGHTS_REQUIRED");
        if(title==null || title.isBlank() || title.strip().length()>255)throw fail(400,"PERSONAL_TITLE_REQUIRED");
        PersonalMediaFiles.Staged staged=null;boolean retained=false;
        try {
            if(file!=null && !file.isEmpty())staged=files.stage(file);
            else if(youtubeUrl!=null && !youtubeUrl.isBlank() && (subtitles==null || subtitles.isBlank())) {
                try{staged=youtube.stage(youtubeUrl.strip(),rights,true);}catch(ResponseStatusException e){throw e;}catch(Exception e){throw fail(400,"PERSONAL_YOUTUBE_UNAVAILABLE");}
            }
            var receipt=library.create(key,staged,title,youtubeUrl,subtitles,rights);
            retained=staged!=null && staged.id().toString().equals(receipt.get("id"));return data(receipt);
        }finally{if(staged!=null && !retained)files.delete(staged.id());}
    }
    @GetMapping("/personal/{id}/cover")
    public ResponseEntity<FileSystemResource> cover(@PathVariable UUID id){
        return db.transaction(()->{String user=library.user();db.lock(user);Path path=covers.ownedCover(user,id);
            return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header("X-Content-Type-Options","nosniff")
                .header("Cross-Origin-Resource-Policy","same-origin").contentType(MediaType.IMAGE_JPEG).body(new FileSystemResource(path));});
    }
    @PostMapping("/personal/{id}/alignment/preview")
    public ResponseEntity<?> alignment(@PathVariable UUID id,@RequestBody PersonalMediaAlignment.Request request){return data(alignment.preview(id,request,null));}
    @PostMapping("/personal/{id}/alignment/sentences/{sentence}/preview")
    public ResponseEntity<?> alignmentSentence(@PathVariable UUID id,@PathVariable int sentence,@RequestBody PersonalMediaAlignment.Request request){return data(alignment.preview(id,request,sentence));}
    @PutMapping("/personal/{id}/transcript")
    public ResponseEntity<?> edit(@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Edit edit){return data(library.edit(id,key,edit));}
    @PostMapping("/personal/{id}/retry")
    public ResponseEntity<?> retry(@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Map<String,Long> body){return data(library.retry(id,key,body.getOrDefault("revision",-1L)));}
    @DeleteMapping("/personal/{id}")
    public ResponseEntity<?> delete(@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key){return data(library.delete(id,key));}
    @GetMapping("/personal/{id}/export")
    public ResponseEntity<?> export(@PathVariable UUID id){return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header(HttpHeaders.CONTENT_DISPOSITION,"attachment; filename=personal-media-"+id+".json").body(library.export(id));}
    @PostMapping("/personal/{id}/dictation")
    public ResponseEntity<?> answer(@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestBody Answer body){return data(practice.answer(id,key,body));}
    @PutMapping("/personal/{id}/progress")
    public ResponseEntity<?> progress(@PathVariable UUID id,@RequestBody Progress body){return data(practice.progress(id,body));}
    @PostMapping(value="/personal/{id}/shadowing",consumes=MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<?> shadowing(@PathVariable UUID id,@RequestHeader("Idempotency-Key") String key,@RequestParam int version,
            @RequestParam int sentenceIndex,@RequestParam String scorer,@RequestParam MultipartFile audio) throws IOException{return data(practice.submit(id,key,version,sentenceIndex,scorer,audio));}
    @PostMapping("/personal/{id}/dictation/reset")
    public ResponseEntity<?> resetDictation(@PathVariable UUID id,@RequestBody Map<String,Integer> body){return data(practice.resetDictation(id,body.getOrDefault("version",-1)));}
    @DeleteMapping("/personal/{id}/attempts/{attempt}")
    public ResponseEntity<?> deleteAttempt(@PathVariable UUID id,@PathVariable UUID attempt){return data(practice.deleteAttempt(id,attempt));}
    @GetMapping("/personal/{id}/attempts/{attempt}")
    public ResponseEntity<?> attempt(@PathVariable UUID id,@PathVariable UUID attempt){return data(practice.attempt(id,attempt));}
    @PostMapping("/personal/{id}/playback")
    public ResponseEntity<?> playback(@PathVariable UUID id){
        String user=library.user();return db.transaction(()->{db.lock(user);var row=db.owned(user,id);
            if(!Set.of("REVIEW","READY").contains(text(row,"state")))throw fail(409,"PERSONAL_NOT_READY");
            Instant expiry=Instant.now().plusSeconds(3600);String audio=null,video=null;
            if(Files.isRegularFile(files.asset(id,"audio.mp3")))audio=ticket(user,id,"audio",expiry);
            if("video/mp4".equals(text(row,"source_type")) && text(row,"source_name")!=null)video=ticket(user,id,"video",expiry);
            return data(new Playback(audio,video,expiry.toString()));
        });
    }
    private String ticket(String user,UUID id,String asset,Instant expiry){
        byte[] bytes=new byte[32];new SecureRandom().nextBytes(bytes);String token=Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        db.jdbc.update("INSERT shadowing.personal_media_tickets(token_hash,media_id,user_id,asset,expires_at) VALUES(?,?,?,?,?)",hash(token),id,user,asset,java.sql.Timestamp.from(expiry));
        return "/shadowing/personal-stream/"+token+"/"+asset;
    }
    @PostMapping("/personal/{id}/source-ticket")
    public ResponseEntity<?> sourceTicket(@PathVariable UUID id){
        String user=library.user();return db.transaction(()->{db.lock(user);var row=db.owned(user,id);
            if(text(row,"source_name")==null || !Files.isRegularFile(files.asset(id,text(row,"source_name"))))throw fail(404,"PERSONAL_NOT_FOUND");
            return data(Map.of("url",ticket(user,id,"source",Instant.now().plusSeconds(300))));
        });
    }
    /** Ticket 256 bit, thu hồi khi xóa, giới hạn một asset; không dùng UUID như quyền truy cập. */
    @GetMapping("/personal-stream/{token}/{asset}")
    public ResponseEntity<FileSystemResource> stream(@PathVariable String token,@PathVariable String asset){
        if(!token.matches("[A-Za-z0-9_-]{43}") || !Set.of("audio","video","source").contains(asset))throw fail(404,"PERSONAL_NOT_FOUND");
        var rows=db.jdbc.queryForList("SELECT m.id,m.source_name,m.source_type FROM shadowing.personal_media_tickets t JOIN shadowing.personal_media m ON m.id=t.media_id AND m.user_id=t.user_id WHERE t.token_hash=? AND t.asset=? AND t.expires_at>SYSUTCDATETIME() AND m.state<>'DELETED'",hash(token),asset);
        if(rows.isEmpty())throw fail(404,"PERSONAL_NOT_FOUND");var row=rows.getFirst();UUID id=UUID.fromString(text(row,"id"));Path path=files.asset(id,asset.equals("audio")?"audio.mp3":text(row,"source_name"));
        if(!Files.isRegularFile(path))throw fail(404,"PERSONAL_NOT_FOUND");
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header("Referrer-Policy","no-referrer").header("X-Content-Type-Options","nosniff")
                .header(HttpHeaders.CONTENT_DISPOSITION,asset.equals("source")?"attachment; filename=personal-source-"+id+"."+text(row,"source_name").replace("source.",""):"inline")
                .contentType(MediaType.parseMediaType(asset.equals("source")?Objects.toString(row.get("source_type"),"application/octet-stream"):asset.equals("audio")?"audio/mpeg":"video/mp4")).body(new FileSystemResource(path));
    }
    private ResponseEntity<?> data(Object result){return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(ApiResponse.success("OK",result));}
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<?> status(ResponseStatusException e){return ResponseEntity.status(e.getStatusCode()).cacheControl(CacheControl.noStore()).body(ApiResponse.error(e.getReason(),e.getStatusCode().value()));}
    @ExceptionHandler({org.springframework.web.bind.ServletRequestBindingException.class,
            org.springframework.web.method.annotation.MethodArgumentTypeMismatchException.class,
            org.springframework.http.converter.HttpMessageNotReadableException.class})
    public ResponseEntity<?> invalidRequest(Exception e){
        String code=e instanceof org.springframework.web.bind.MissingRequestHeaderException missing
                && "Idempotency-Key".equalsIgnoreCase(missing.getHeaderName())
                ? "PERSONAL_IDEMPOTENCY_KEY_REQUIRED" : "PERSONAL_INVALID_REQUEST";
        return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).body(ApiResponse.error(code,400));
    }
    @ExceptionHandler(Exception.class)
    public ResponseEntity<?> unexpected(Exception e){return ResponseEntity.status(503).cacheControl(CacheControl.noStore()).body(ApiResponse.error("PERSONAL_UNAVAILABLE",503));}
}
