package com.example.tnenglish.listening.config;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.multipart.MultipartHttpServletRequest;
import org.springframework.web.multipart.MultipartResolver;
import org.springframework.web.multipart.support.StandardServletMultipartResolver;

/** Shared servlet ceiling supports personal media; Dictation retains its smaller file/request limits. */
@Configuration(proxyBeanMethods = false)
public class ListeningMultipart {
    @Bean(name = "multipartResolver")
    MultipartResolver multipartResolver() {
        return new StandardServletMultipartResolver() {
            @Override public MultipartHttpServletRequest resolveMultipart(HttpServletRequest request) {
                boolean dictation = request.getRequestURI().equals("/admin/dictation-lessons")
                        || request.getRequestURI().startsWith("/admin/dictation-lessons/");
                long requestLimit = 21L * 1024 * 1024;
                long fileLimit = 20L * 1024 * 1024;
                if (dictation && request.getContentLengthLong() > requestLimit)
                    throw new MaxUploadSizeExceededException(requestLimit);
                MultipartHttpServletRequest resolved = super.resolveMultipart(request);
                if (!dictation) return resolved;
                try {
                    long size = 0;
                    for (var part : resolved.getParts()) {
                        size += part.getSize();
                        if (part.getSubmittedFileName() != null && part.getSize() > fileLimit)
                            throw new MaxUploadSizeExceededException(fileLimit);
                    }
                    if (size > requestLimit) throw new MaxUploadSizeExceededException(requestLimit);
                    return resolved;
                } catch (RuntimeException error) {
                    cleanupMultipart(resolved);
                    throw error;
                } catch (Exception error) {
                    cleanupMultipart(resolved);
                    throw new org.springframework.web.multipart.MultipartException("Unable to read Dictation upload", error);
                }
            }
        };
    }
}
