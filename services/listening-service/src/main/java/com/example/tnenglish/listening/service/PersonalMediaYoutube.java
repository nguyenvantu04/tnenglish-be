package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import com.example.tnenglish.mediacore.MediaAudioPipeline;
import com.example.tnenglish.listening.service.ShadowingRuntimeSettingsService;
import org.springframework.stereotype.Component;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Semaphore;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;

/** Nhập YouTube được chủ sở hữu cho phép: giới hạn trước download và trước STT; không dùng API Admin. */
@Component
public class PersonalMediaYoutube {
    private final PersonalMediaDb db;
    private final PersonalMediaFiles files;
    private final PersonalMediaLibrary library;
    private final ShadowingRuntimeSettingsService settings;
    private final Semaphore slots=new Semaphore(2);
    private final Set<String> users=ConcurrentHashMap.newKeySet();
    public PersonalMediaYoutube(PersonalMediaDb db,PersonalMediaFiles files,PersonalMediaLibrary library,ShadowingRuntimeSettingsService settings){this.db=db;this.files=files;this.library=library;this.settings=settings;}
    public PersonalMediaFiles.Staged stage(String url,boolean rights,boolean needsAi) throws Exception {
        library.premium();if(!rights)throw fail(400,"PERSONAL_RIGHTS_REQUIRED");
        String video=MediaAudioPipeline.extractYoutubeVideoId(url);
        if(!MediaAudioPipeline.isValidYoutubeUrl(url) || video==null)throw fail(400,"PERSONAL_YOUTUBE_INVALID");
        String user=library.user();if(!users.add(user))throw fail(409,"PERSONAL_BUSY");
        boolean acquired=false,retained=false;UUID id=UUID.randomUUID();
        try {
            if(!slots.tryAcquire())throw fail(503,"PERSONAL_BUSY");acquired=true;
            Files.createDirectories(files.dir(id));var config=settings.mediaPipelineConfig();
            String clean="https://www.youtube.com/watch?v="+video;
            var metadata=publicCommand(config.buildYtDlpBaseCommand(config.playerClients()));
            metadata.addAll(List.of("--skip-download","--no-warnings","--no-progress","--dump-single-json","--",clean));
            Path info=files.asset(id,"youtube-metadata.json");PersonalMediaFiles.run(metadata,info,40);
            @SuppressWarnings("unchecked") Map<String,Object> data=db.decode(Files.readString(info),Map.class);
            Object raw=data.get("duration");double duration=raw instanceof Number n?n.doubleValue():0;
            if(Boolean.TRUE.equals(data.get("is_live")) || !Double.isFinite(duration) || duration<=0 || duration>files.maxSeconds)throw fail(400,"PERSONAL_DURATION_INVALID");
            // Kiểm tra sớm tránh tải vô ích; create() sẽ kiểm tra/reserve lại dưới user lock trước STT.
            db.transaction(()->{db.lock(user);if(library.storage(user)+(long)Math.ceil(duration*25000)>files.storageLimit)throw fail(409,"PERSONAL_STORAGE_LIMIT");if(needsAi && library.usage(user)+(int)Math.ceil(duration)>files.monthlySeconds)throw fail(429,"PERSONAL_AI_LIMIT");return null;});
            Files.deleteIfExists(info);
            var command=publicCommand(config.buildYtDlpBaseCommand(config.playerClients()));
            command.addAll(List.of("--no-warnings","--no-progress","--no-part","--no-continue","--max-filesize",String.valueOf(files.maxBytes),"--match-filter","!is_live & duration <= "+files.maxSeconds,"-f","bestaudio/best","-o",files.dir(id).resolve("youtube-source.%(ext)s").toString(),"--",clean));
            Path log=files.asset(id,"youtube-download.log");PersonalMediaFiles.run(command,log,300);Files.deleteIfExists(log);
            Path source;
            try(var paths=Files.list(files.dir(id))){source=paths.filter(p->p.getFileName().toString().startsWith("youtube-source.") && Files.isRegularFile(p)).findFirst().orElseThrow(()->fail(400,"PERSONAL_MEDIA_INVALID"));}
            if(Files.size(source)>files.maxBytes)throw fail(413,"PERSONAL_FILE_TOO_LARGE");
            files.probe(source);Path audio=files.asset(id,"source.mp3");files.audio(source,audio);Files.deleteIfExists(source);
            long bytes=Files.size(audio);if(bytes>files.maxBytes)throw fail(413,"PERSONAL_FILE_TOO_LARGE");
            var staged=new PersonalMediaFiles.Staged(id,"source.mp3","audio/mpeg",bytes,hash(Files.readAllBytes(audio)));
            retained=true;return staged;
        } finally {if(!retained)files.delete(id);if(acquired)slots.release();users.remove(user);}
    }
    /** Không mượn cookie/tài khoản Admin để tải video riêng tư cho người dùng Premium. */
    private static ArrayList<String> publicCommand(List<String> configured){
        var command=new ArrayList<String>();
        for(int i=0;i<configured.size();i++){
            String arg=configured.get(i);
            if(Set.of("--cookies","--cookies-from-browser").contains(arg)){i++;continue;}
            command.add(arg);
        }
        command.addAll(List.of("--ignore-config","--no-cookies","--no-cookies-from-browser","--socket-timeout","20"));
        return command;
    }
}
