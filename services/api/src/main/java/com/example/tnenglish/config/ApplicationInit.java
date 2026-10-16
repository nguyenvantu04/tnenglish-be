package com.example.tnenglish.config;

import com.example.tnenglish.entity.User;
import com.example.tnenglish.enums.Role;
import com.example.tnenglish.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.crypto.password.PasswordEncoder;

@Configuration
@RequiredArgsConstructor
@Slf4j
public class ApplicationInit {
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;

    @Value("${app.admin.email}")
    private String adminEmail;

    @Value("${app.admin.password}")
    String adminPassword;

    @Value("${app.init-admin.enabled}")
    boolean initAdminEnabled;

    @Bean
    ApplicationRunner run() {
        return args -> {
            adminInit();
        };
    }

    public void adminInit() {
        if (!initAdminEnabled) {
            return;
        }
        if (userRepository.findByEmailIgnoreCase(adminEmail).isPresent()) {
            return;
        }
        User admin = User.builder()
                .email(adminEmail)
                .passwordHash(passwordEncoder.encode(adminPassword))
                .role(Role.ADMIN)
                .userName("ADMIN")
                .build();
        userRepository.save(admin);
        log.warn("Tạo tài khoản admin mặc định thành công, Hãy đổi mật khẩu sau khi đăng nhập");
    }
}
