package com.example.tnenglish.vocabularyservice.catalog;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.api.VocabularyAdminContentController;
import com.example.tnenglish.vocabularyservice.catalog.application.AdminContentService;
import com.example.tnenglish.vocabularyservice.config.VocabularySecurityConfiguration;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.exception.VocabularyExceptionHandler;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.config.BeanFactoryPostProcessor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.core.env.MapPropertySource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockServletContext;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.support.AnnotationConfigWebApplicationContext;
import org.springframework.web.servlet.config.annotation.EnableWebMvc;

import java.util.Date;
import java.util.Map;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** Real decoder/filter/method-security/MVC, service double. No real network or database write. */
class AdminContentHttpSecurityTest {
    private static final String SECRET = "test-secret-key-at-least-64-characters-long-for-hs512-admin-content-tests";
    private AnnotationConfigWebApplicationContext context;
    private MockMvc mvc;
    private AdminContentService content;

    @Configuration
    @EnableWebMvc
    @EnableWebSecurity
    @Import({VocabularySecurityConfiguration.class, VocabularyAdminContentController.class, VocabularyExceptionHandler.class})
    static class WebConfig {
        @Bean ObjectMapper objectMapper() { return new ObjectMapper().findAndRegisterModules(); }
        @Bean static BeanFactoryPostProcessor contentDouble() {
            return factory -> factory.registerSingleton("adminContentService", mock(AdminContentService.class));
        }
    }

    @BeforeEach void setup() {
        context = new AnnotationConfigWebApplicationContext();
        context.setServletContext(new MockServletContext());
        context.getEnvironment().getPropertySources().addFirst(new MapPropertySource("test-jwt", Map.of("tnenglish.jwt.secret-key", SECRET)));
        context.register(WebConfig.class);
        context.refresh();
        content = context.getBean(AdminContentService.class);
        mvc = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
    }
    @AfterEach void stop() { if (context != null) context.close(); }

    @Test void importPreviewAndCommitRequireAdminUserIdAndBindNormalizedAddOnlyBatch() throws Exception {
        String base = "/vocabulary/admin/content/word-sets/99/import";
        String body = "{\"expectedCollectionVersion\":3,\"rows\":[{\"word\":\" apple \",\"meaning\":\" fruit \"}]}";
        for (String path : java.util.List.of(base, base + "/preview")) {
            mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isUnauthorized());
            mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                    .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isForbidden());
            mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                    .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isUnauthorized())
                    .andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
            for (String invalid : java.util.List.of("null", "{", "{}",
                    "{\"expectedCollectionVersion\":2147483648,\"rows\":[]}",
                    "{\"expectedCollectionVersion\":2147483647,\"rows\":[{\"word\":\"x\",\"meaning\":\"y\"}]}",
                    "{\"expectedCollectionVersion\":0,\"rows\":[]}",
                    "{\"expectedCollectionVersion\":3,\"rows\":[]}",
                    "{\"expectedCollectionVersion\":3,\"rows\":[null]}",
                    "{\"expectedCollectionVersion\":3,\"rows\":[{\"word\":\" \",\"meaning\":\"y\"}]}")) {
                mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(invalid)).andExpect(status().isUnprocessableEntity())
                        .andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
            }
        }
        verifyNoInteractions(content);
        var row = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft.Row("apple", "fruit");
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(3, java.util.List.of(row), false);
        when(content.previewWordImport(99, draft, "admin-id")).thenReturn(new AdminContentService.ImportPreview(
                99, 7, 3, java.util.List.of(new AdminContentService.ImportRow(row, false, true))));
        mvc.perform(post(base + "/preview").header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isOk()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.wordSetId").value(99)).andExpect(jsonPath("$.data.collectionId").value(7))
                .andExpect(jsonPath("$.data.collectionVersion").value(3))
                .andExpect(jsonPath("$.data.rows[0].row.word").value("apple"))
                .andExpect(jsonPath("$.data.rows[0].existingSpelling").value(true));
        var acknowledged = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordImportDraft(3, java.util.List.of(row), true);
        when(content.importWords(99, acknowledged, "admin-id")).thenReturn(new AdminContentService.ImportedWords(99, 7, 4, java.util.List.of(101L)));
        mvc.perform(post(base).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON)
                        .content(body.substring(0, body.length() - 1) + ",\"acknowledgeDuplicates\":true}"))
                .andExpect(status().isCreated()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.wordSetId").value(99)).andExpect(jsonPath("$.data.collectionId").value(7))
                .andExpect(jsonPath("$.data.collectionVersion").value(4)).andExpect(jsonPath("$.data.wordIds[0]").value(101));
        verify(content).previewWordImport(99, draft, "admin-id"); verify(content).importWords(99, acknowledged, "admin-id");
    }

    @Test void importPreviewAndCommitPreserveDomainResponsesWithoutInventedReceipt() throws Exception {
        String base = "/vocabulary/admin/content/word-sets/99/import";
        String body = "{\"expectedCollectionVersion\":3,\"rows\":[{\"word\":\"apple\",\"meaning\":\"fruit\"}]}";
        for (var code : java.util.List.of(VocabularyErrorCode.REQUEST_INVALID, VocabularyErrorCode.WRITES_DISABLED,
                VocabularyErrorCode.REVISION_CONFLICT, VocabularyErrorCode.RESOURCE_NOT_FOUND)) {
            int status = switch (code) {
                case REQUEST_INVALID -> 422; case WRITES_DISABLED -> 503; case REVISION_CONFLICT -> 409; default -> 404;
            };
            when(content.previewWordImport(eq(99L), any(), eq("admin-id"))).thenThrow(new AppException(code));
            when(content.importWords(eq(99L), any(), eq("admin-id"))).thenThrow(new AppException(code));
            for (String path : java.util.List.of(base, base + "/preview")) {
                mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON).content(body))
                        .andExpect(status().is(status)).andExpect(header().string("X-Domain-Code", code.name()));
            }
        }
    }

    @Test void anonymousAndOrdinaryUserCannotReachAdminService() throws Exception {
        mvc.perform(get("/vocabulary/admin/content/collections/1/words")).andExpect(status().isUnauthorized());
        mvc.perform(get("/vocabulary/admin/content/collections/1/words").header(HttpHeaders.AUTHORIZATION, bearer("USER", true)))
                .andExpect(status().isForbidden()).andExpect(header().string("X-Domain-Code", "FORBIDDEN"));
        verifyNoInteractions(content);
    }

    @Test void unitWordDiscoveryIsAdminOnlyAndBindsScopeSearchAndPaging() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/99/words";
        mvc.perform(get(path)).andExpect(status().isUnauthorized());
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true)))
                .andExpect(status().isForbidden()).andExpect(header().string("X-Domain-Code", "FORBIDDEN"));
        verifyNoInteractions(content);
        var bounds = new com.example.tnenglish.vocabularyservice.catalog.application.PageBounds(1, 5);
        when(content.wordSetWords(99, "pear", 1, 5)).thenReturn(
                com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse.of(
                        java.util.List.of(new AdminContentService.WordRow(101, "pear", "fruit", 99, "Food", 2)), bounds, 6));
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .param("keyword", "pear").param("page", "1").param("size", "5").accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.items[0].wordSetId").value(99))
                .andExpect(jsonPath("$.data.items[0].word").value("pear"))
                .andExpect(jsonPath("$.data.page").value(1)).andExpect(jsonPath("$.data.totalElements").value(6));
        verify(content).wordSetWords(99, "pear", 1, 5);
    }

    @Test void wordSetDiscoveryIsAdminOnlyAndBindsScopeSearchAndPaging() throws Exception {
        String path = "/vocabulary/admin/content/collections/1/word-sets";
        mvc.perform(get(path)).andExpect(status().isUnauthorized());
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true)))
                .andExpect(status().isForbidden()).andExpect(header().string("X-Domain-Code", "FORBIDDEN"));
        verifyNoInteractions(content);
        var bounds = new com.example.tnenglish.vocabularyservice.catalog.application.PageBounds(2, 5);
        when(content.wordSets(1, "%", 2, 5)).thenReturn(
                com.example.tnenglish.vocabularyservice.catalog.api.CatalogResponses.PageResponse.of(
                        java.util.List.of(new AdminContentService.WordSetRow(99, "Empty % unit", null, 7)), bounds, 11));
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .param("keyword", "%").param("page", "2").param("size", "5").accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.items[0].id").value(99))
                .andExpect(jsonPath("$.data.items[0].name").value("Empty % unit"))
                .andExpect(jsonPath("$.data.items[0].displayOrder").value(7))
                .andExpect(jsonPath("$.data.items[0].draft").doesNotExist())
                .andExpect(jsonPath("$.data.page").value(2)).andExpect(jsonPath("$.data.totalElements").value(11));
        verify(content).wordSets(1, "%", 2, 5);
    }

    @Test void wordSetGroupRequiresAdminUserIdAndBindsExplicitOrAutomaticReplacement() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/99/group";
        String body = "{\"expectedCollectionVersion\":3,\"groupKey\":\" food \",\"groupLabel\":\" Food \",\"groupSortOrder\":-5}";
        mvc.perform(get(path)).andExpect(status().isUnauthorized());
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))).andExpect(status().isForbidden());
        mvc.perform(put(path).contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isUnauthorized());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isForbidden());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isUnauthorized())
                .andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        for (String invalid : new String[]{"{}", "null", "{bad", "{\"expectedCollectionVersion\":0}",
                "{\"expectedCollectionVersion\":2147483647}", "{\"expectedCollectionVersion\":2147483648}",
                "{\"expectedCollectionVersion\":3,\"groupKey\":\"food\"}",
                "{\"expectedCollectionVersion\":3,\"groupLabel\":\"Orphan\"}",
                "{\"expectedCollectionVersion\":3,\"groupSortOrder\":1}",
                "{\"expectedCollectionVersion\":3,\"groupKey\":\"cefr:B1\",\"groupLabel\":\"Reserved\"}",
                "{\"expectedCollectionVersion\":3,\"groupKey\":\"food\",\"groupLabel\":\"Food\",\"groupSortOrder\":2147483648}"}) {
            mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                    .contentType(MediaType.APPLICATION_JSON).content(invalid).accept(MediaType.APPLICATION_JSON))
                    .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        }
        verifyNoInteractions(content);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(3, "food", "Food", -5);
        var result = new AdminContentService.WordSetGroup(99, 1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(4, "food", "Food", -5));
        when(content.wordSetGroup(99)).thenReturn(result);
        when(content.updateWordSetGroup(99, draft, "admin-id")).thenReturn(result);
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)).accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.draft.groupKey").value("food"));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                .contentType(MediaType.APPLICATION_JSON).content(body).accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.id").value(99)).andExpect(jsonPath("$.data.collectionId").value(1))
                .andExpect(jsonPath("$.data.draft.expectedCollectionVersion").value(4))
                .andExpect(jsonPath("$.data.draft.groupKey").value("food"))
                .andExpect(jsonPath("$.data.draft.groupLabel").value("Food"))
                .andExpect(jsonPath("$.data.draft.groupSortOrder").value(-5));
        verify(content).updateWordSetGroup(99, draft, "admin-id");
        var automatic = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(4, null, null, null);
        when(content.updateWordSetGroup(99, automatic, "admin-id")).thenReturn(new AdminContentService.WordSetGroup(99, 1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(5, null, null, null)));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"expectedCollectionVersion\":4,\"groupKey\":null,\"groupLabel\":null,\"groupSortOrder\":null}")
                .accept(MediaType.APPLICATION_JSON)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.draft.expectedCollectionVersion").value(5))
                .andExpect(jsonPath("$.data.draft.groupKey").doesNotExist())
                .andExpect(jsonPath("$.data.draft.groupLabel").doesNotExist())
                .andExpect(jsonPath("$.data.draft.groupSortOrder").doesNotExist());
        verify(content).updateWordSetGroup(99, automatic, "admin-id");
    }

    @Test void wordSetGroupPreservesInvalidDisabledConflictAndMissingResponses() throws Exception {
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetGroupDraft(3, "food", "Food", null);
        when(content.updateWordSetGroup(99, draft, "admin-id"))
                .thenThrow(new AppException(VocabularyErrorCode.REQUEST_INVALID))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT))
                .thenThrow(new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        int[] statuses = {422, 503, 409, 404}; int index = 0;
        for (var code : new VocabularyErrorCode[]{VocabularyErrorCode.REQUEST_INVALID, VocabularyErrorCode.WRITES_DISABLED,
                VocabularyErrorCode.REVISION_CONFLICT, VocabularyErrorCode.RESOURCE_NOT_FOUND}) {
            mvc.perform(put("/vocabulary/admin/content/word-sets/99/group")
                    .header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)).contentType(MediaType.APPLICATION_JSON)
                    .content("{\"expectedCollectionVersion\":3,\"groupKey\":\"food\",\"groupLabel\":\"Food\",\"groupSortOrder\":null}")
                    .accept(MediaType.APPLICATION_JSON)).andExpect(status().is(statuses[index++]))
                    .andExpect(header().string("X-Domain-Code", code.name()));
        }
    }

    @Test void wordSetLevelRequiresAdminUserIdAndBindsValidatedReplacement() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/99/level";
        String body = "{\"expectedCollectionVersion\":3,\"cefrLevel\":\" B2 \"}";
        mvc.perform(get(path)).andExpect(status().isUnauthorized());
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))).andExpect(status().isForbidden());
        mvc.perform(put(path).contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isUnauthorized());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isForbidden());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isUnauthorized())
                .andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        for (String invalid : new String[]{"{}", "null", "{bad", "{\"expectedCollectionVersion\":0}",
                "{\"expectedCollectionVersion\":2147483647}", "{\"expectedCollectionVersion\":2147483648}",
                "{\"expectedCollectionVersion\":3,\"cefrLevel\":\"b2\"}", "{\"expectedCollectionVersion\":3,\"cefrLevel\":\"C3\"}"}) {
            mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                    .contentType(MediaType.APPLICATION_JSON).content(invalid).accept(MediaType.APPLICATION_JSON))
                    .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        }
        verifyNoInteractions(content);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(3, "B2");
        var result = new AdminContentService.WordSetLevel(99, 1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(4, "B2"));
        when(content.wordSetLevel(99)).thenReturn(result);
        when(content.updateWordSetLevel(99, draft, "admin-id")).thenReturn(result);
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)).accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.draft.cefrLevel").value("B2"));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                .contentType(MediaType.APPLICATION_JSON).content(body).accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.id").value(99)).andExpect(jsonPath("$.data.collectionId").value(1))
                .andExpect(jsonPath("$.data.draft.expectedCollectionVersion").value(4))
                .andExpect(jsonPath("$.data.draft.cefrLevel").value("B2"));
        verify(content).updateWordSetLevel(99, draft, "admin-id");
        var cleared = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(4, null);
        when(content.updateWordSetLevel(99, cleared, "admin-id")).thenReturn(new AdminContentService.WordSetLevel(99, 1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(5, null)));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                .contentType(MediaType.APPLICATION_JSON).content("{\"expectedCollectionVersion\":4,\"cefrLevel\":null}")
                .accept(MediaType.APPLICATION_JSON)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.draft.expectedCollectionVersion").value(5))
                .andExpect(jsonPath("$.data.draft.cefrLevel").doesNotExist());
        verify(content).updateWordSetLevel(99, cleared, "admin-id");
    }

    @Test void wordSetLevelPreservesInvalidDisabledConflictAndMissingResponses() throws Exception {
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetLevelDraft(3, "A1");
        when(content.updateWordSetLevel(99, draft, "admin-id"))
                .thenThrow(new AppException(VocabularyErrorCode.REQUEST_INVALID))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT))
                .thenThrow(new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        int[] statuses = {422, 503, 409, 404}; int index = 0;
        for (var code : new VocabularyErrorCode[]{VocabularyErrorCode.REQUEST_INVALID, VocabularyErrorCode.WRITES_DISABLED,
                VocabularyErrorCode.REVISION_CONFLICT, VocabularyErrorCode.RESOURCE_NOT_FOUND}) {
            mvc.perform(put("/vocabulary/admin/content/word-sets/99/level")
                    .header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)).contentType(MediaType.APPLICATION_JSON)
                    .content("{\"expectedCollectionVersion\":3,\"cefrLevel\":\"A1\"}").accept(MediaType.APPLICATION_JSON))
                    .andExpect(status().is(statuses[index++])).andExpect(header().string("X-Domain-Code", code.name()));
        }
    }

    @Test void wordSetOrderingRequiresAdminUserIdAndBindsVersionDirection() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/99/order";
        String body = "{\"expectedCollectionVersion\":3,\"direction\":\"UP\"}";
        mvc.perform(put(path).contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isUnauthorized());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                        .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isForbidden());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        for (String invalid : new String[]{"{}", "null", "{\"expectedCollectionVersion\":0,\"direction\":\"UP\"}",
                "{\"expectedCollectionVersion\":3}", "{\"expectedCollectionVersion\":3,\"direction\":\"up\"}",
                "{\"expectedCollectionVersion\":2147483647,\"direction\":\"DOWN\"}", "{bad"}) {
            mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                            .contentType(MediaType.APPLICATION_JSON).content(invalid).accept(MediaType.APPLICATION_JSON))
                    .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        }
        verifyNoInteractions(content);
        when(content.moveWordSet(99, 3, "UP", "admin-id")).thenReturn(new AdminContentService.MovedWordSet(99, 1, 4, -2));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(body).accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.id").value(99)).andExpect(jsonPath("$.data.collectionId").value(1))
                .andExpect(jsonPath("$.data.collectionVersion").value(4)).andExpect(jsonPath("$.data.displayOrder").value(-2));
        verify(content).moveWordSet(99, 3, "UP", "admin-id");
    }

    @Test void wordSetOrderingPreservesBoundaryDisabledConflictAndMissingResponses() throws Exception {
        when(content.moveWordSet(99, 3, "DOWN", "admin-id"))
                .thenThrow(new AppException(VocabularyErrorCode.REQUEST_INVALID))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT))
                .thenThrow(new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        for (var code : new VocabularyErrorCode[]{VocabularyErrorCode.REQUEST_INVALID, VocabularyErrorCode.WRITES_DISABLED,
                VocabularyErrorCode.REVISION_CONFLICT, VocabularyErrorCode.RESOURCE_NOT_FOUND}) {
            mvc.perform(put("/vocabulary/admin/content/word-sets/99/order")
                            .header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)).contentType(MediaType.APPLICATION_JSON)
                            .content("{\"expectedCollectionVersion\":3,\"direction\":\"DOWN\"}").accept(MediaType.APPLICATION_JSON))
                    .andExpect(status().is(code.httpStatus())).andExpect(header().string("X-Domain-Code", code.domainCode()));
        }
        verify(content, times(4)).moveWordSet(99, 3, "DOWN", "admin-id");
    }

    @Test void emptySetDeletionRequiresAdminUserIdVersionAndReturnsAuthoritativeParent() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/99";
        mvc.perform(delete(path).param("expectedCollectionVersion", "3")).andExpect(status().isUnauthorized());
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                        .param("expectedCollectionVersion", "3")).andExpect(status().isForbidden());
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .param("expectedCollectionVersion", "3"))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)))
                .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        for (String version : new String[]{"0", "-1", "invalid", "2147483648"}) {
            mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                            .param("expectedCollectionVersion", version))
                    .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        }
        verifyNoInteractions(content);
        when(content.deleteEmptyWordSet(99, 3, "admin-id")).thenReturn(new AdminContentService.DeletedWordSet(99, 1, 4));
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .param("expectedCollectionVersion", "3").accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.id").value(99)).andExpect(jsonPath("$.data.collectionId").value(1))
                .andExpect(jsonPath("$.data.collectionVersion").value(4));
        verify(content).deleteEmptyWordSet(99, 3, "admin-id");
    }

    @Test void emptySetDeletionPreservesValidationDisabledAndConflictResponses() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/99";
        when(content.deleteEmptyWordSet(99, 3, "admin-id"))
                .thenThrow(new AppException(VocabularyErrorCode.REQUEST_INVALID))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT));
        for (int statusCode : new int[]{422, 503, 409}) {
            mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                            .param("expectedCollectionVersion", "3").accept(MediaType.APPLICATION_JSON))
                    .andExpect(status().is(statusCode))
                    .andExpect(header().string("X-Domain-Code", statusCode == 422 ? "REQUEST_INVALID"
                            : statusCode == 503 ? "WRITES_DISABLED" : "REVISION_CONFLICT"));
        }
        verify(content, times(3)).deleteEmptyWordSet(99, 3, "admin-id");
    }

    @Test void emptyCollectionDeletionRequiresAdminUserIdAndValidVersion() throws Exception {
        String path = "/vocabulary/admin/content/collections/99";
        mvc.perform(delete(path).param("expectedVersion", "3")).andExpect(status().isUnauthorized());
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true)).param("expectedVersion", "3"))
                .andExpect(status().isForbidden());
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false)).param("expectedVersion", "3"))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)))
                .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        for (String version : new String[]{"0", "-1", "invalid", "2147483648"}) {
            mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)).param("expectedVersion", version))
                    .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        }
        verifyNoInteractions(content);
        when(content.deleteEmptyCollection(99, 3, "admin-id")).thenReturn(new AdminContentService.DeletedCollection(99, 3));
        mvc.perform(delete(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .param("expectedVersion", "3").accept(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.id").value(99)).andExpect(jsonPath("$.data.deletedVersion").value(3));
        verify(content).deleteEmptyCollection(99, 3, "admin-id");
    }

    @Test void emptyCollectionDeletionPreservesValidationDisabledConflictAndMissingResponses() throws Exception {
        when(content.deleteEmptyCollection(99, 3, "admin-id"))
                .thenThrow(new AppException(VocabularyErrorCode.REQUEST_INVALID))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT))
                .thenThrow(new AppException(VocabularyErrorCode.RESOURCE_NOT_FOUND));
        for (var code : new VocabularyErrorCode[]{VocabularyErrorCode.REQUEST_INVALID, VocabularyErrorCode.WRITES_DISABLED,
                VocabularyErrorCode.REVISION_CONFLICT, VocabularyErrorCode.RESOURCE_NOT_FOUND}) {
            mvc.perform(delete("/vocabulary/admin/content/collections/99").header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                            .param("expectedVersion", "3").accept(MediaType.APPLICATION_JSON))
                    .andExpect(status().is(code.httpStatus())).andExpect(header().string("X-Domain-Code", code.domainCode()));
        }
        verify(content, times(4)).deleteEmptyCollection(99, 3, "admin-id");
    }

    @Test void createCollectionRequiresAdminUserIdAndReturnsServerOwnedDraftRoute() throws Exception {
        String path = "/vocabulary/admin/content/collections";
        String json = "{\"name\":\"New collection\",\"description\":null,\"thumbnailUrl\":null,\"accessLevel\":\"PREMIUM\"}";
        mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isUnauthorized());
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isForbidden());
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        verifyNoInteractions(content);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(
                "New collection", null, null, "PREMIUM");
        when(content.createCollection(draft, "admin-id")).thenReturn(new AdminContentService.CreatedCollection(
                99, "new-collection-server-suffix", "PREMIUM", false,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(1, "New collection", null, null)));
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isCreated()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.id").value(99))
                .andExpect(jsonPath("$.data.slug").value("new-collection-server-suffix"))
                .andExpect(jsonPath("$.data.accessLevel").value("PREMIUM"))
                .andExpect(jsonPath("$.data.published").value(false))
                .andExpect(jsonPath("$.data.draft.expectedVersion").value(1))
                .andExpect(jsonPath("$.data.draft.name").value("New collection"));
        verify(content).createCollection(draft, "admin-id");
    }

    @Test void createCollectionPreservesMalformedInvalidAndDisabledDomainResponses() throws Exception {
        String path = "/vocabulary/admin/content/collections";
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content("{"))
                .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        verifyNoInteractions(content);
        when(content.createCollection(any(), eq("admin-id")))
                .thenThrow(new AppException(VocabularyErrorCode.REQUEST_INVALID))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED));
        String json = "{\"name\":\"New collection\",\"description\":null,\"thumbnailUrl\":null,\"accessLevel\":null}";
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        var missingAccess = new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(
                "New collection", null, null, null);
        verify(content).createCollection(missingAccess, "admin-id");
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json.replace(":null}", ":\"FREE\"}")))
                .andExpect(status().isServiceUnavailable()).andExpect(header().string("X-Domain-Code", "WRITES_DISABLED"));
        verify(content).createCollection(new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionCreateDraft(
                "New collection", null, null, "FREE"), "admin-id");
    }

    @Test void createWordSetRequiresAdminUserIdAndReturnsAuthoritativeParentVersion() throws Exception {
        String path = "/vocabulary/admin/content/collections/1/word-sets";
        String json = "{\"expectedCollectionVersion\":3,\"name\":\"New unit\",\"description\":null}";
        mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isUnauthorized());
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isForbidden());
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        verifyNoInteractions(content);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(3, "New unit", null);
        when(content.createWordSet(1, draft, "admin-id")).thenReturn(new AdminContentService.WordSetContent(99, 1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(4, "New unit", null)));
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isCreated()).andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.id").value(99)).andExpect(jsonPath("$.data.collectionId").value(1))
                .andExpect(jsonPath("$.data.draft.expectedCollectionVersion").value(4))
                .andExpect(jsonPath("$.data.draft.name").value("New unit"));
        verify(content).createWordSet(1, draft, "admin-id");
    }

    @Test void createWordSetPreservesMalformedDisabledAndStaleDomainResponses() throws Exception {
        String path = "/vocabulary/admin/content/collections/1/word-sets";
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content("{"))
                .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        verifyNoInteractions(content);
        when(content.createWordSet(eq(1L), any(), eq("admin-id")))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT));
        String json = "{\"expectedCollectionVersion\":3,\"name\":\"New unit\",\"description\":null}";
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isServiceUnavailable()).andExpect(header().string("X-Domain-Code", "WRITES_DISABLED"));
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isConflict()).andExpect(header().string("X-Domain-Code", "REVISION_CONFLICT"));
    }

    @Test void createWordRequiresAdminUserIdAndReturnsAuthoritativeCreatedContent() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/7/words";
        String json = "{\"expectedCollectionVersion\":3,\"word\":\"pear\",\"meaning\":\"fruit\"}";
        mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isUnauthorized());
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isForbidden());
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        verifyNoInteractions(content);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordCreateDraft(3, "pear", "fruit");
        when(content.createWord(7, draft, "admin-id")).thenReturn(new AdminContentService.WordContent(99, 1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminContentDraft(
                        1, "pear", "fruit", null, null, null, null, null, null, null, null, null, null, null, null, null)));
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.data.id").value(99))
                .andExpect(jsonPath("$.data.collectionId").value(1))
                .andExpect(jsonPath("$.data.draft.expectedVersion").value(1))
                .andExpect(jsonPath("$.data.draft.word").value("pear"));
        verify(content).createWord(7, draft, "admin-id");
    }

    @Test void createWordPreservesMalformedDisabledAndStaleDomainResponses() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/7/words";
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content("{"))
                .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        verifyNoInteractions(content);
        when(content.createWord(eq(7L), any(), eq("admin-id")))
                .thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED))
                .thenThrow(new AppException(VocabularyErrorCode.REVISION_CONFLICT));
        String json = "{\"expectedCollectionVersion\":3,\"word\":\"pear\",\"meaning\":\"fruit\"}";
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isServiceUnavailable()).andExpect(header().string("X-Domain-Code", "WRITES_DISABLED"));
        mvc.perform(post(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isConflict()).andExpect(header().string("X-Domain-Code", "REVISION_CONFLICT"));
    }

    @Test void signedAdminWithoutUserIdCannotWriteButValidAdminUsesUserIdNotSubject() throws Exception {
        String path = "/vocabulary/admin/content/collections/1/publication";
        String json = "{\"expectedVersion\":2,\"published\":true}";
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        verifyNoInteractions(content);
        when(content.publish(1, 2, true, "admin-id")).thenReturn(new AdminContentService.Publication(1, 3, true));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.contentVersion").value(3))
                .andExpect(jsonPath("$.data.published").value(true));
        verify(content).publish(1, 2, true, "admin-id");
    }

    @Test void malformedRequestsAndDisabledWritesHaveDomainResponses() throws Exception {
        String path = "/vocabulary/admin/content/words/7";
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content("{"))
                .andExpect(status().isUnprocessableEntity()).andExpect(header().string("X-Domain-Code", "REQUEST_INVALID"));
        verifyNoInteractions(content);
        when(content.updateWord(eq(7L), any(), eq("admin-id"))).thenThrow(new AppException(VocabularyErrorCode.WRITES_DISABLED));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"expectedVersion\":1,\"word\":\"apple\",\"meaning\":\"fruit\"}"))
                .andExpect(status().isServiceUnavailable()).andExpect(header().string("X-Domain-Code", "WRITES_DISABLED"));
    }

    @Test void metadataWriteEnforcesRoleAndUserIdAndReturnsAuthoritativeVersion() throws Exception {
        String path = "/vocabulary/admin/content/collections/1/metadata";
        String json = "{\"expectedVersion\":1,\"name\":\"Updated\",\"description\":null,\"thumbnailUrl\":null}";
        mvc.perform(put(path).contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isUnauthorized());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isForbidden());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isUnauthorized()).andExpect(header().string("X-Domain-Code", "AUTH_REQUIRED"));
        verifyNoInteractions(content);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(1, "Updated", null, null);
        when(content.updateCollection(1, draft, "admin-id")).thenReturn(new AdminContentService.CollectionContent(1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminCollectionDraft(2, "Updated", null, null)));
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.draft.expectedVersion").value(2));
        verify(content).updateCollection(1, draft, "admin-id");
    }

    @Test void wordSetMetadataEnforcesReadAndWriteRolesIdentityAndParentVersion() throws Exception {
        String path = "/vocabulary/admin/content/word-sets/7/metadata";
        String json = "{\"expectedCollectionVersion\":3,\"name\":\"Unit\",\"description\":null}";
        mvc.perform(get(path)).andExpect(status().isUnauthorized());
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))).andExpect(status().isForbidden());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("USER", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isForbidden());
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", false))
                        .contentType(MediaType.APPLICATION_JSON).content(json)).andExpect(status().isUnauthorized());
        verifyNoInteractions(content);
        var draft = new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(3, "Unit", null);
        var saved = new AdminContentService.WordSetContent(7, 1,
                new com.example.tnenglish.vocabularyservice.catalog.application.AdminWordSetDraft(4, "Unit", null));
        when(content.updateWordSet(7, draft, "admin-id")).thenReturn(saved);
        when(content.wordSetContent(7)).thenReturn(saved);
        mvc.perform(put(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true))
                        .contentType(MediaType.APPLICATION_JSON).content(json))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.collectionId").value(1))
                .andExpect(jsonPath("$.data.draft.expectedCollectionVersion").value(4));
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, bearer("ADMIN", true)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.id").value(7));
        verify(content).updateWordSet(7, draft, "admin-id");
    }

    private static String bearer(String role, boolean userId) throws Exception {
        var claims = new JWTClaimsSet.Builder().subject("login-not-user-id").claim("role", role)
                .expirationTime(new Date(System.currentTimeMillis() + 60_000));
        if (userId) claims.claim("userId", "admin-id");
        SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS512), claims.build());
        jwt.sign(new MACSigner(SECRET));
        return "Bearer " + jwt.serialize();
    }
}
