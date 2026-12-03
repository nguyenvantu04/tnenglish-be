package com.example.tnenglish.listening.storage;

import com.example.tnenglish.listening.repository.PersonalMediaDb;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.TimeUnit;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.fail;

/** Private root nằm NGOÀI uploads: API cũ có public /uploads/** nên không dùng thư mục đó. */
@Component
public class PersonalMediaFiles {
    public final Path root;
    public final long maxBytes;
    public final int maxSeconds;
    public final long storageLimit;
    public final int monthlySeconds;
    public final String ffmpeg;
    public final String ffprobe;
    public PersonalMediaFiles(@Value("${app.personal-media.root:./private-media/personal}") String root,
            @Value("${app.personal-media.max-file-bytes:209715200}") long maxBytes,
            @Value("${app.personal-media.max-duration-seconds:1200}") int maxSeconds,
            @Value("${app.personal-media.storage-bytes:1073741824}") long storageLimit,
            @Value("${app.personal-media.monthly-ai-seconds:7200}") int monthlySeconds,
            @Value("${app.shadowing.ffmpeg-path:ffmpeg}") String ffmpeg,
            @Value("${app.personal-media.ffprobe:ffprobe}") String ffprobe) {
        this.root=Path.of(root).toAbsolutePath().normalize();this.maxBytes=maxBytes;this.maxSeconds=maxSeconds;
        this.storageLimit=storageLimit;this.monthlySeconds=monthlySeconds;this.ffmpeg=ffmpeg;this.ffprobe=ffprobe;
        if(maxBytes<1 || maxSeconds<1 || monthlySeconds<1 || storageLimit<maxBytes)throw new IllegalArgumentException("Invalid personal media limits");
        Path publicUploads=Path.of("./uploads").toAbsolutePath().normalize();
        String configured=System.getenv("SHADOWING_UPLOAD_ROOT");if(configured==null)configured=System.getenv("APP_UPLOAD_ROOT");
        if(this.root.startsWith(publicUploads) || configured!=null && this.root.startsWith(Path.of(configured).toAbsolutePath().normalize()))throw new IllegalArgumentException("Private media root must be outside public uploads");
    }
    public Path dir(UUID id) {return root.resolve(id.toString());}
    public Path asset(UUID id,String name) {
        if(name==null || !name.matches("[A-Za-z0-9._-]{1,120}"))throw fail(404,"PERSONAL_NOT_FOUND");
        Path path=dir(id).resolve(name).normalize();
        if(!path.startsWith(root) || Files.isSymbolicLink(path) || Files.isSymbolicLink(dir(id)))throw fail(404,"PERSONAL_NOT_FOUND");
        try{if(Files.exists(path) && !path.toRealPath().startsWith(root.toRealPath()))throw fail(404,"PERSONAL_NOT_FOUND");}catch(IOException e){throw fail(404,"PERSONAL_NOT_FOUND");}return path;
    }
    public record Staged(UUID id,String name,String type,long bytes,String hash) {}
    public Staged stage(MultipartFile file) throws IOException {
        if(file==null || file.isEmpty())throw fail(400,"PERSONAL_FILE_REQUIRED");
        if(file.getSize()>maxBytes)throw fail(413,"PERSONAL_FILE_TOO_LARGE");
        UUID id=UUID.randomUUID();Path dir=dir(id);Files.createDirectories(dir);
        try {
            Path temp=dir.resolve("source.bin");MessageDigest digest=MessageDigest.getInstance("SHA-256");
            long count=0;
            try(var input=file.getInputStream();var out=Files.newOutputStream(temp,StandardOpenOption.CREATE_NEW)) {
                byte[] buffer=new byte[65536];int n;
                while((n=input.read(buffer))!=-1){count+=n;if(count>maxBytes)throw fail(413,"PERSONAL_FILE_TOO_LARGE");out.write(buffer,0,n);digest.update(buffer,0,n);}
            }
            byte[] magic;
            try(var input=Files.newInputStream(temp)){magic=input.readNBytes(16);}
            String ext=detect(magic);String name="source."+ext;
            Files.move(temp,dir.resolve(name));
            String type=switch(ext){case "mp4"->"video/mp4";case "wav"->"audio/wav";default->"audio/mpeg";};
            return new Staged(id,name,type,count,HexFormat.of().formatHex(digest.digest()));
        } catch(Exception e){delete(id);if(e instanceof RuntimeException r)throw r;throw new IOException("Cannot stage private media",e);}
    }
    private String detect(byte[] b) {
        if(b.length>=12 && new String(b,4,4,StandardCharsets.US_ASCII).equals("ftyp"))return "mp4";
        if(b.length>=12 && new String(b,0,4,StandardCharsets.US_ASCII).equals("RIFF") && new String(b,8,4,StandardCharsets.US_ASCII).equals("WAVE"))return "wav";
        if(b.length>=3 && (new String(b,0,3,StandardCharsets.US_ASCII).equals("ID3") || (b[0]&255)==255 && (b[1]&224)==224))return "mp3";
        throw fail(400,"PERSONAL_FORMAT_UNSUPPORTED");
    }
    public record Probe(double duration,boolean video) {}
    public Probe probe(Path source) {
        try {return probeChecked(source);} catch(IOException e){throw fail(400,"PERSONAL_MEDIA_INVALID");}
    }
    private Probe probeChecked(Path source) throws IOException {
        Path info=source.resolveSibling("probe-"+UUID.randomUUID()+".txt");
        try {
            run(List.of(ffprobe,"-v","error","-protocol_whitelist","file,pipe","-show_entries","format=duration:stream=codec_type","-of","default=noprint_wrappers=1",source.toString()),info,30);
            String text=Files.readString(info);double duration=0;
            for(String line:text.split("\\R"))if(line.startsWith("duration="))try{duration=Double.parseDouble(line.substring(9));}catch(NumberFormatException ignored){}
            if(!Double.isFinite(duration) || duration<=0 || duration>maxSeconds || !text.contains("codec_type=audio"))throw fail(400,"PERSONAL_DURATION_INVALID");
            return new Probe(duration,text.contains("codec_type=video"));
        } finally {Files.deleteIfExists(info);}
    }
    public void audio(Path source,Path output) throws IOException {
        Path log=output.resolveSibling("encode.log");
        try {run(List.of(ffmpeg,"-nostdin","-v","error","-y","-protocol_whitelist","file,pipe","-i",source.toString(),"-t",String.valueOf(maxSeconds),"-vn","-c:a","libmp3lame","-b:a","96k","-write_xing","0","-ac","1","-ar","44100",output.toString()),log,300);
            if(!Files.isRegularFile(output) || Files.size(output)==0)throw fail(400,"PERSONAL_MEDIA_INVALID");
        } finally {Files.deleteIfExists(log);}
    }
    public static void run(List<String> command,Path log,int seconds) throws IOException {
        Process process=new ProcessBuilder(command).redirectErrorStream(true).redirectOutput(log.toFile()).start();
        try {
            if(!process.waitFor(seconds,TimeUnit.SECONDS)){process.destroyForcibly();throw new IOException("Media operation timed out");}
            if(process.exitValue()!=0)throw new IOException("Media operation failed");
        } catch(InterruptedException e){Thread.currentThread().interrupt();process.destroyForcibly();throw new IOException("Media operation interrupted");}
        finally {if(process.isAlive())process.destroyForcibly();}
    }
    public long size(UUID id) {
        if(!Files.isDirectory(dir(id)))return 0;
        try(var files=Files.walk(dir(id))){return files.filter(Files::isRegularFile).mapToLong(p->{try{return Files.size(p);}catch(IOException e){return 0;}}).sum();}
        catch(IOException e){throw fail(503,"PERSONAL_STORAGE_UNAVAILABLE");}
    }
    public void delete(UUID id) {
        if(!Files.exists(dir(id)))return;
        try(var paths=Files.walk(dir(id))){for(Path p:paths.sorted(Comparator.reverseOrder()).toList())Files.deleteIfExists(p);}
        catch(IOException ignored){/* Tombstone được worker dọn lại; không phục vụ media đã xóa. */}
    }
}
