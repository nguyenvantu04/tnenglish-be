package com.example.tnenglish;

import com.example.tnenglish.dto.request.CategoryCreateRequest;
import com.example.tnenglish.dto.request.CategoryUpdateRequest;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import jakarta.validation.ValidatorFactory;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Exercises the constraints used by the existing @Valid admin controller, without DB writes. */
class CategoryRequestValidationTest {
    private static final ValidatorFactory FACTORY = Validation.buildDefaultValidatorFactory();
    private static final Validator VALIDATOR = FACTORY.getValidator();

    @AfterAll
    static void closeValidator() {
        FACTORY.close();
    }

    @Test
    void omittedUpdateNameRemainsValidButExplicitBlankNameIsRejected() {
        assertTrue(VALIDATOR.validate(new CategoryUpdateRequest(null, "Description only")).isEmpty());
        for (String blank : new String[]{"", " ", "\t\n\r"}) {
            var violations = VALIDATOR.validate(new CategoryUpdateRequest(blank, "Description"));
            assertTrue(violations.stream().anyMatch(v -> v.getPropertyPath().toString().equals("name")),
                    "An explicit blank update must not erase the category name");
        }
    }

    @Test
    void preservesOptionalPatchAndExistingLengthBounds() {
        assertTrue(VALIDATOR.validate(new CategoryUpdateRequest(null, null)).isEmpty());
        assertTrue(VALIDATOR.validate(new CategoryUpdateRequest("Chủ đề Travel", "")).isEmpty());
        assertTrue(VALIDATOR.validate(new CategoryUpdateRequest("n".repeat(100), "d".repeat(500))).isEmpty());
        assertFalse(VALIDATOR.validate(new CategoryUpdateRequest("n".repeat(101), null)).isEmpty());
        assertFalse(VALIDATOR.validate(new CategoryUpdateRequest(null, "d".repeat(501))).isEmpty());
    }

    @Test
    void createStillRequiresNameAndUsesTheSameLengthBounds() {
        assertFalse(VALIDATOR.validate(new CategoryCreateRequest(null, null)).isEmpty());
        assertFalse(VALIDATOR.validate(new CategoryCreateRequest(" \t", null)).isEmpty());
        assertTrue(VALIDATOR.validate(new CategoryCreateRequest("n".repeat(100), "d".repeat(500))).isEmpty());
        assertFalse(VALIDATOR.validate(new CategoryCreateRequest("n".repeat(101), null)).isEmpty());
        assertFalse(VALIDATOR.validate(new CategoryCreateRequest("Valid", "d".repeat(501))).isEmpty());
    }
}
