package com.example.tnenglish.authservice;

import com.example.tnenglish.authservice.config.InternalTokenFilter;
import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

class InternalTokenFilterTest {

    @Test
    @DisplayName("Sai/thiếu X-Internal-Token → 401, không đi tiếp filter chain")
    void rejectsMissingOrWrongToken() throws Exception {
        InternalTokenFilter filter = new InternalTokenFilter("secret-1");

        MockHttpServletRequest noHeader = new MockHttpServletRequest("GET", "/internal/users/1/summary");
        MockHttpServletResponse res1 = new MockHttpServletResponse();
        FilterChain chain = mock(FilterChain.class);
        filter.doFilter(noHeader, res1, chain);
        assertThat(res1.getStatus()).isEqualTo(401);
        verify(chain, never()).doFilter(noHeader, res1);

        MockHttpServletRequest wrong = new MockHttpServletRequest("GET", "/internal/users/1/summary");
        wrong.addHeader("X-Internal-Token", "wrong");
        MockHttpServletResponse res2 = new MockHttpServletResponse();
        filter.doFilter(wrong, res2, chain);
        assertThat(res2.getStatus()).isEqualTo(401);
    }

    @Test
    @DisplayName("Đúng token → cho đi tiếp")
    void acceptsCorrectToken() throws Exception {
        InternalTokenFilter filter = new InternalTokenFilter("secret-1");
        MockHttpServletRequest req = new MockHttpServletRequest("GET", "/internal/users/1/summary");
        req.addHeader("X-Internal-Token", "secret-1");
        MockHttpServletResponse res = new MockHttpServletResponse();
        FilterChain chain = mock(FilterChain.class);

        filter.doFilter(req, res, chain);

        verify(chain).doFilter(req, res);
        assertThat(res.getStatus()).isEqualTo(200);
    }
}
