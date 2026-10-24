package com.example.tnenglish.common;

import com.example.tnenglish.common.websocket.HandshakeTokenExtractor;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.server.ServletServerHttpRequest;
import org.springframework.mock.web.MockHttpServletRequest;

import static org.assertj.core.api.Assertions.assertThat;

/** Trích token handshake: query param (qua gateway) và header Authorization. */
class HandshakeTokenExtractorTest {

    @Test
    @DisplayName("Query param ?token=... được trích ra")
    void extractsFromQueryParam() {
        MockHttpServletRequest servletRequest = new MockHttpServletRequest("GET", "/ws-shadow");
        servletRequest.setParameter("token", "abc.def.ghi");

        assertThat(HandshakeTokenExtractor.extract(new ServletServerHttpRequest(servletRequest)))
                .isEqualTo("abc.def.ghi");
    }

    @Test
    @DisplayName("Header Authorization: Bearer được dùng khi không có query token")
    void extractsFromAuthorizationHeader() {
        MockHttpServletRequest servletRequest = new MockHttpServletRequest("GET", "/ws-shadow");
        servletRequest.addHeader("Authorization", "Bearer xyz.token");

        assertThat(HandshakeTokenExtractor.extract(new ServletServerHttpRequest(servletRequest)))
                .isEqualTo("xyz.token");
    }

    @Test
    @DisplayName("Không có token ở đâu → null")
    void returnsNullWhenMissing() {
        MockHttpServletRequest servletRequest = new MockHttpServletRequest("GET", "/ws-shadow");

        assertThat(HandshakeTokenExtractor.extract(new ServletServerHttpRequest(servletRequest)))
                .isNull();
    }
}
