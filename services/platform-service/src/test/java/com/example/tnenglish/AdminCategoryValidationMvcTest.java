package com.example.tnenglish;

import com.example.tnenglish.controller.AdminCategoryController;
import com.example.tnenglish.dto.request.CategoryUpdateRequest;
import com.example.tnenglish.dto.response.CategoryResponse;
import com.example.tnenglish.service.interfaces.CategoryService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.junit.jupiter.api.AfterEach;
import org.springframework.validation.beanvalidation.LocalValidatorFactoryBean;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** MVC binding/validation only: standalone setup does not activate method security or DB persistence. */
class AdminCategoryValidationMvcTest {
    private CategoryService service;
    private MockMvc mvc;
    private LocalValidatorFactoryBean validator;

    @AfterEach
    void closeValidator() {
        if (validator != null) validator.close();
    }

    @BeforeEach
    void setUp() {
        service = mock(CategoryService.class);
        validator = new LocalValidatorFactoryBean();
        validator.afterPropertiesSet();
        mvc = MockMvcBuilders.standaloneSetup(new AdminCategoryController(service))
                .setValidator(validator).build();
    }

    @Test
    void explicitBlankNamesAreRejectedBeforeServiceMutation() throws Exception {
        for (String body : new String[]{"{\"name\":\"\"}", "{\"name\":\"   \"}", "{\"name\":\"\\t\\n\"}"}) {
            mvc.perform(put("/admin/categories/7").contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest());
        }
        verifyNoInteractions(service);
    }

    @Test
    void omittedNameStillAllowsDescriptionOnlyUpdateAndReturnsAuthoritativeResponse() throws Exception {
        when(service.update(eq(7L), any())).thenReturn(new CategoryResponse(7L, "Original", "stable-slug", "New", null, null));
        mvc.perform(put("/admin/categories/7").contentType(MediaType.APPLICATION_JSON)
                        .accept(MediaType.APPLICATION_JSON)
                        .content("{\"description\":\"New\"}"))
                .andExpect(status().isOk())
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.data.name").value("Original"))
                .andExpect(jsonPath("$.data.slug").value("stable-slug"))
                .andExpect(jsonPath("$.data.description").value("New"));
        verify(service).update(7L, new CategoryUpdateRequest(null, "New"));
    }

    @Test
    void overlongNamesAndDescriptionsAreRejectedBeforeServiceMutation() throws Exception {
        mvc.perform(put("/admin/categories/7").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"" + "n".repeat(101) + "\"}"))
                .andExpect(status().isBadRequest());
        mvc.perform(put("/admin/categories/7").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"description\":\"" + "d".repeat(501) + "\"}"))
                .andExpect(status().isBadRequest());
        verifyNoInteractions(service);
    }
}
