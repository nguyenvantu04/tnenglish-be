package com.example.tnenglish.common.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;
import org.springframework.util.StringUtils;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;

/**
 * Chuẩn hóa biến fallback {@code APP_UPLOAD_ROOT} về thư mục {@code <repo-root>/uploads}
 * khi service được chạy từ thư mục con (ví dụ {@code services/api}, {@code services/shadowing-service}
 * hoặc {@code services/}) — tránh tự sinh thêm nhiều thư mục {@code uploads/} rải rác.
 *
 * <p>Mọi cấu hình tường minh (biến môi trường {@code APP_UPLOAD_ROOT}, {@code DICTATION_UPLOAD_ROOT},
 * {@code SHADOWING_UPLOAD_ROOT}, {@code SPEAKING_UPLOAD_ROOT}, {@code VOCABULARY_UPLOAD_ROOT},
 * system property hoặc {@code app.*.upload-dir}) luôn có độ ưu tiên cao hơn.
 */
public class UploadRootEnvironmentPostProcessor implements EnvironmentPostProcessor, Ordered {

    static final String PROPERTY_SOURCE_NAME = "tnenglishUploadRootDefaults";
    static final String UPLOAD_ROOT_KEY = "APP_UPLOAD_ROOT";

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        if (StringUtils.hasText(environment.getProperty(UPLOAD_ROOT_KEY))) {
            return;
        }
        Path repoRoot = findBackendRepoRoot(Path.of("").toAbsolutePath().normalize());
        if (repoRoot == null) {
            return;
        }
        String uploadsDir = repoRoot.resolve("uploads").toAbsolutePath().normalize().toString().replace('\\', '/');
        environment.getPropertySources().addLast(
                new MapPropertySource(PROPERTY_SOURCE_NAME, Map.of(UPLOAD_ROOT_KEY, uploadsDir))
        );
    }

    private static Path findBackendRepoRoot(Path startDir) {
        Path current = startDir;
        for (int depth = 0; depth <= 4 && current != null; depth++) {
            if (Files.isRegularFile(current.resolve("pom.xml"))
                    && Files.isDirectory(current.resolve("services"))) {
                return current;
            }
            current = current.getParent();
        }
        return null;
    }

    @Override
    public int getOrder() {
        return Ordered.LOWEST_PRECEDENCE;
    }
}
