package com.truereport.shared.web;

import com.truereport.shared.error.ApiException;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

import static org.junit.jupiter.api.Assertions.*;

/**
 * QA-A2: pagination edges are rejected with 400, never silently clamped.
 */
class PageValidatorTest {

    @Test
    void validWindowPassesThrough() {
        assertEquals(new PageValidator.ValidatedPage(0, 20), PageValidator.validate(0, 20));
        assertEquals(new PageValidator.ValidatedPage(3, 100), PageValidator.validate(3, 100));
        assertEquals(new PageValidator.ValidatedPage(0, 1), PageValidator.validate(0, 1));
    }

    @Test
    void negativePageIs400() {
        ApiException thrown = assertThrows(ApiException.class,
                () -> PageValidator.validate(-1, 20));
        assertEquals(HttpStatus.BAD_REQUEST, thrown.status());
        assertEquals("INVALID_PAGINATION", thrown.code());
    }

    @Test
    void zeroSizeIs400() {
        ApiException thrown = assertThrows(ApiException.class,
                () -> PageValidator.validate(0, 0));
        assertEquals(HttpStatus.BAD_REQUEST, thrown.status());
    }

    @Test
    void oversizedPageIs400() {
        ApiException thrown = assertThrows(ApiException.class,
                () -> PageValidator.validate(0, 99999));
        assertEquals(HttpStatus.BAD_REQUEST, thrown.status());
        assertThrows(ApiException.class, () -> PageValidator.validate(0, 101));
    }
}
