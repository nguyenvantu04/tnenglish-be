package com.example.tnenglish.listening.service;

import com.example.tnenglish.listening.repository.PersonalMediaDb;
import com.example.tnenglish.listening.storage.PersonalMediaFiles;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.*;
import java.net.URI;
import java.net.http.*;
import java.nio.file.*;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.atomic.AtomicBoolean;
import static com.example.tnenglish.listening.repository.PersonalMediaDb.*;

/** Ảnh riêng: không phục vụ URL ngoài/ảnh gốc; giải mã giới hạn và mã hóa JPEG bỏ metadata. */
@Service
public class PersonalMediaCovers {
    private static final int MAX_INPUT=2*1024*1024;
    private final PersonalMediaDb db;
    private final PersonalMediaFiles files;
    private final AtomicBoolean active=new AtomicBoolean();
    private final HttpClient http=HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(8))
            .followRedirects(HttpClient.Redirect.NEVER).build();
    public PersonalMediaCovers(PersonalMediaDb db,PersonalMediaFiles files){this.db=db;this.files=files;}

    public byte[] prepare(String base64) {
        if(base64==null)return null;
        if(base64.length()>2800000)throw fail(413,"PERSONAL_COVER_INVALID");
        try{return normalize(Base64.getDecoder().decode(base64));}
        catch(Exception e){throw fail(400,"PERSONAL_COVER_INVALID");}
    }
    private byte[] normalize(byte[] input) throws IOException {
        if(input.length==0 || input.length>MAX_INPUT)throw new IOException("Image size");
        try(var stream=ImageIO.createImageInputStream(new ByteArrayInputStream(input))) {
            var readers=ImageIO.getImageReaders(stream);if(!readers.hasNext())throw new IOException("Image format");
            var reader=readers.next();
            try {
                if(!Set.of("jpeg","jpg","png").contains(reader.getFormatName().toLowerCase(Locale.ROOT)))throw new IOException("Image format");
                reader.setInput(stream,true,true);int w=reader.getWidth(0),h=reader.getHeight(0);
                if(w<16 || h<16 || w>8192 || h>8192 || (long)w*h>12000000)throw new IOException("Image dimensions");
                BufferedImage source=reader.read(0),target=new BufferedImage(640,360,BufferedImage.TYPE_INT_RGB);
                var g=target.createGraphics();
                try {
                    g.setColor(Color.WHITE);g.fillRect(0,0,640,360);
                    g.setRenderingHint(RenderingHints.KEY_INTERPOLATION,RenderingHints.VALUE_INTERPOLATION_BICUBIC);
                    double ratio=Math.max(640.0/w,360.0/h);int width=(int)Math.ceil(w*ratio),height=(int)Math.ceil(h*ratio);
                    g.drawImage(source,(640-width)/2,(360-height)/2,width,height,null);
                } finally {g.dispose();source.flush();}
                var out=new ByteArrayOutputStream();if(!ImageIO.write(target,"jpg",out))throw new IOException("Image encode");target.flush();
                return out.toByteArray();
            } finally {reader.dispose();}
        }
    }
    /** Gọi trong transaction + user lock. File bất biến để request ảnh đang chạy không đọc nửa file. */
    public String save(String user,UUID id,byte[] jpeg) {
        String name="cover-"+hash(jpeg).substring(0,32)+".jpg";
        Path path=files.asset(id,name);
        try {
            long physical=files.size(id),extra=Files.exists(path)?0:jpeg.length;
            Long used=db.jdbc.queryForObject("SELECT COALESCE(SUM(storage_bytes),0) FROM shadowing.personal_media WHERE user_id=? AND id<>?",Long.class,user,id);
            if((used==null?0:used)+physical+extra>files.storageLimit)throw fail(409,"PERSONAL_STORAGE_LIMIT");
            if(!Files.exists(path)) {
                Path temp=files.asset(id,"cover-write-"+UUID.randomUUID()+".tmp");
                try {Files.write(temp,jpeg,StandardOpenOption.CREATE_NEW);Files.move(temp,path,StandardCopyOption.ATOMIC_MOVE);}
                finally {Files.deleteIfExists(temp);}
            }
            return name;
        } catch(IOException e){throw fail(503,"PERSONAL_STORAGE_UNAVAILABLE");}
    }
    public Path ownedCover(String user,UUID id) {
        var row=db.owned(user,id);String name=text(row,"cover_name");
        if(name==null || !name.matches("cover-[a-f0-9]{32}\\.jpg"))throw fail(404,"PERSONAL_NOT_FOUND");
        Path path=files.asset(id,name);if(!Files.isRegularFile(path))throw fail(404,"PERSONAL_NOT_FOUND");return path;
    }
    private byte[] automatic(UUID id,Map<String,Object> row) throws Exception {
        if("YOUTUBE".equals(text(row,"source_kind"))) {
            String video=text(row,"youtube_id");if(video==null || !video.matches("[A-Za-z0-9_-]{11}"))return null;
            // Host cố định, không redirect/cookie/URL từ metadata hoặc từ client (tránh SSRF).
            var request=HttpRequest.newBuilder(URI.create("https://i.ytimg.com/vi/"+video+"/hqdefault.jpg"))
                    .timeout(Duration.ofSeconds(15)).GET().build();
            var response=http.send(request,info->new LimitedImageBody());
            if(response.statusCode()!=200)return null;
            return normalize(response.body());
        }
        if(!"VIDEO".equals(text(row,"source_kind")))return null;
        Path source=files.asset(id,text(row,"source_name")),temp=files.asset(id,"cover-frame-"+UUID.randomUUID()+".jpg"),log=files.asset(id,"cover-frame-"+UUID.randomUUID()+".log");
        try {
            PersonalMediaFiles.run(List.of(files.ffmpeg,"-nostdin","-v","error","-y","-protocol_whitelist","file,pipe","-ss","0","-i",source.toString(),"-frames:v","1","-vf","scale=640:360:force_original_aspect_ratio=increase,crop=640:360","-update","1",temp.toString()),log,30);
            if(Files.size(temp)>MAX_INPUT)return null;return normalize(Files.readAllBytes(temp));
        } finally {Files.deleteIfExists(temp);Files.deleteIfExists(log);}
    }
    /** Le timeout HTTP couvre le corps; arrêt immédiat au-delà de 2 MB même sans Content-Length. */
    private static final class LimitedImageBody implements HttpResponse.BodySubscriber<byte[]> {
        private final HttpResponse.BodySubscriber<byte[]> delegate=HttpResponse.BodySubscribers.ofByteArray();
        private java.util.concurrent.Flow.Subscription subscription;
        private long count;
        public java.util.concurrent.CompletionStage<byte[]> getBody(){return delegate.getBody();}
        public void onSubscribe(java.util.concurrent.Flow.Subscription s){subscription=s;delegate.onSubscribe(s);}
        public void onNext(List<java.nio.ByteBuffer> buffers){
            for(var buffer:buffers)count+=buffer.remaining();
            if(count>MAX_INPUT){subscription.cancel();delegate.onError(new IOException("Image size"));return;}
            delegate.onNext(buffers);
        }
        public void onError(Throwable error){delegate.onError(error);}
        public void onComplete(){delegate.onComplete();}
    }
    @Scheduled(fixedDelayString="${app.personal-media.cover-delay-ms:5000}")
    public void tick() {
        if(!active.compareAndSet(false,true))return;
        try {
            // Bao gồm bài cũ: một lần thử, lỗi ảnh không đổi trạng thái media hoặc gọi lại STT.
            var jobs=db.jdbc.queryForList("SELECT TOP 1 id,user_id FROM shadowing.personal_media WHERE state IN ('READY','REVIEW') AND cover_name IS NULL AND cover_auto_attempted=0 ORDER BY created_at");
            if(jobs.isEmpty())return;var job=jobs.getFirst();UUID id=UUID.fromString(text(job,"id"));String user=text(job,"user_id");
            var snapshot=db.transaction(()->{db.lock(user);var row=db.owned(user,id);
                if(db.jdbc.update("UPDATE shadowing.personal_media SET cover_auto_attempted=1 WHERE id=? AND cover_auto_attempted=0 AND cover_name IS NULL AND state IN ('READY','REVIEW')",id)!=1)return null;return row;});
            if(snapshot==null)return;byte[] image=automatic(id,snapshot);if(image==null)return;
            db.transaction(()->{db.lock(user);var current=db.owned(user,id);
                if(text(current,"cover_name")!=null || number(current,"revision")!=number(snapshot,"revision"))return null;
                String name=save(user,id,image);
                db.jdbc.update("UPDATE shadowing.personal_media SET cover_name=?,storage_bytes=?,revision=revision+1,updated_at=SYSUTCDATETIME() WHERE id=?",name,files.size(id),id);return null;});
        } catch(Exception ignored){/* Schema chưa áp/ảnh hỏng/nguồn không có ảnh: dùng fallback, không làm hỏng media. */}
        finally {active.set(false);}
    }
}
