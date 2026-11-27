package com.example.tnenglish.shadowingservice.catalog;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.FileSystemResource;
import org.springframework.http.*;
import org.springframework.stereotype.Component;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.server.ResponseStatusException;
import com.example.tnenglish.common.dto.ApiResponse;

import java.io.IOException;
import java.nio.file.*;
import java.util.Map;
import java.util.UUID;

/** Service-owned assets. No remote downloads, no path supplied by the editor, no shared-media deletion. */
@RestController
@RequestMapping("/shadowing")
public class ShadowingCatalogMedia {
    private final Path root;
    public ShadowingCatalogMedia(@Value("${app.shadowing.catalog-media-dir:./uploads/shadowing/catalog}") String root){
        this.root=Path.of(root).toAbsolutePath().normalize();
    }
    @PostMapping(value="/admin/media",consumes=MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasRole('ADMIN')")
    public ApiResponse<Map<String,String>> upload(@RequestParam("file") MultipartFile file)throws IOException {
        String type=file.getContentType()==null?"":file.getContentType().split(";")[0].toLowerCase(java.util.Locale.ROOT);
        String ext=switch(type){case "audio/mpeg"->"mp3";case "audio/wav","audio/x-wav"->"wav";case "audio/mp4","audio/x-m4a"->"m4a";case "audio/ogg"->"ogg";case "audio/webm"->"webm";default->null;};
        if(ext==null || file.isEmpty() || file.getSize()>10*1024*1024) throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Audio up to 10 MB required");
        Files.createDirectories(root);
        Path target=root.resolve(UUID.randomUUID()+"."+ext);
        // Header checks reject HTML/executable uploads even if the request spoofs its MIME type.
        byte[] bytes=file.getBytes();
        boolean valid=switch(ext){
            case "mp3" -> bytes.length>=3 && (bytes[0]=='I' && bytes[1]=='D' && bytes[2]=='3' || (bytes[0]&255)==255 && (bytes[1]&224)==224);
            case "wav" -> bytes.length>=12 && new String(bytes,0,4,java.nio.charset.StandardCharsets.US_ASCII).equals("RIFF") && new String(bytes,8,4,java.nio.charset.StandardCharsets.US_ASCII).equals("WAVE");
            case "ogg" -> bytes.length>=4 && new String(bytes,0,4,java.nio.charset.StandardCharsets.US_ASCII).equals("OggS");
            case "m4a" -> bytes.length>=12 && new String(bytes,4,4,java.nio.charset.StandardCharsets.US_ASCII).equals("ftyp");
            case "webm" -> bytes.length>=4 && (bytes[0]&255)==0x1a && (bytes[1]&255)==0x45 && (bytes[2]&255)==0xdf && (bytes[3]&255)==0xa3;
            default -> false;
        };
        if(!valid) throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid audio format");
        Files.write(target,bytes,StandardOpenOption.CREATE_NEW);
        return ApiResponse.success("Đã tải audio Shadowing",Map.of("url","/shadowing/catalog-media/"+target.getFileName()));
    }
    @GetMapping("/catalog-media/{*file}")
    public ResponseEntity<FileSystemResource> read(@PathVariable String file)throws IOException {
        String relative=file.replaceFirst("^/","");
        if(relative.isBlank() || relative.contains("..") || relative.contains("\\") || !relative.matches("[A-Za-z0-9/_-]+\\.(mp3|wav|m4a|ogg|webm|png|jpg|jpeg|webp)"))
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        Path target=root.resolve(relative).normalize();
        if(!target.startsWith(root) || !Files.isRegularFile(target,LinkOption.NOFOLLOW_LINKS) || !target.toRealPath().startsWith(root.toRealPath()))
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        String name=target.getFileName().toString();
        String type=name.endsWith(".mp3")?"audio/mpeg":name.endsWith(".wav")?"audio/wav":name.endsWith(".m4a")?"audio/mp4":name.endsWith(".ogg")?"audio/ogg":name.endsWith(".webm")?"audio/webm":name.endsWith(".png")?"image/png":name.endsWith(".webp")?"image/webp":"image/jpeg";
        return ResponseEntity.ok().header("X-Content-Type-Options","nosniff").header("Referrer-Policy","no-referrer")
                .cacheControl(CacheControl.noStore()).contentType(MediaType.parseMediaType(type)).body(new FileSystemResource(target));
    }
}
