package com.truereport.shared.web;

import com.truereport.shared.error.ApiException;
import org.springframework.http.HttpStatus;

/**
 * Single pagination rule for every list endpoint (remediation QA-A2).
 *
 * <p>{@code page} is zero-based and must be {@code >= 0}; {@code size} is
 * clamped to {@code 1..MAX_SIZE}. Anything else is a 400, never a silent
 * clamp to page 0 or an unbounded fetch.
 */
public final class PageValidator {

    public static final int MAX_SIZE = 100;

    private PageValidator() {
    }

    public record ValidatedPage(int page, int size) {
    }

    public static ValidatedPage validate(int page, int size) {
        if (page < 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PAGINATION",
                    "error.badRequest", "Page must be 0 or greater");
        }
        if (size < 1 || size > MAX_SIZE) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PAGINATION",
                    "error.badRequest",
                    "Size must be between 1 and " + MAX_SIZE);
        }
        return new ValidatedPage(page, size);
    }
}
