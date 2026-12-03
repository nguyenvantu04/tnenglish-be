package com.example.tnenglish.topics;

import com.example.tnenglish.common.topics.TopicSnapshot;
import org.junit.jupiter.api.*;
import org.springframework.context.annotation.*;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import java.util.List;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

class TopicControllerSecurityTest {
    @Configuration @EnableMethodSecurity
    static class Config {
        @Bean TopicService service() { return mock(TopicService.class); }
        @Bean TopicController controller(TopicService service) { return new TopicController(service); }
    }
    @AfterEach void clear() { SecurityContextHolder.clearContext(); }
    @Test void onlyAdminsMayReadOrMutateTopics() {
        try(var context=new AnnotationConfigApplicationContext(Config.class)) {
            var controller=context.getBean(TopicController.class); var service=context.getBean(TopicService.class);
            SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken("learner","",List.of(new SimpleGrantedAuthority("ROLE_USER"))));
            assertThatThrownBy(()->controller.list("",0,20,false)).isInstanceOf(AccessDeniedException.class);
            assertThatThrownBy(()->controller.create(new TopicService.Draft("x",null,null,0L),SecurityContextHolder.getContext().getAuthentication())).isInstanceOf(AccessDeniedException.class);
            verifyNoInteractions(service);
            SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken("admin","",List.of(new SimpleGrantedAuthority("ROLE_ADMIN"))));
            when(service.snapshot()).thenReturn(new TopicSnapshot(1,0,List.of()));
            assertThat(controller.list("",0,20,false).data().items()).isEmpty();
        }
    }
    @Test void internalTokenIsRequiredAndBlankConfigurationFailsClosed() {
        var service=mock(TopicService.class);
        var controller=new InternalTopicController(service,"secret");
        assertThatThrownBy(()->controller.snapshot(null)).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
        assertThatThrownBy(()->controller.validate("wrong",List.of(1L))).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
        assertThatThrownBy(()->new InternalTopicController(service,"").snapshot("")).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
        verifyNoInteractions(service);
        when(service.snapshot()).thenReturn(new TopicSnapshot(1,0,List.of()));
        assertThat(controller.snapshot("secret").revision()).isZero();
    }
}
