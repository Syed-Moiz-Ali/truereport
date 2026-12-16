package com.truereport.shared.error;

import com.truereport.shared.i18n.TranslationReviewRequiredException;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.context.MessageSource;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.ProblemDetail;
import org.springframework.validation.BeanPropertyBindingResult;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.multipart.MultipartException;
import org.springframework.web.multipart.support.MissingServletRequestPartException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.util.List;
import java.util.Locale;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

/**
 * FULLTEST F2 (shared error): ApiExceptionHandler envelope shaping —
 * ApiException with/without field issues, platform-admin vs localized
 * detail text, bean-validation failures, not-found/illegal-argument/
 * data-integrity mappings, multipart 413/400 envelopes, and the
 * aggregated translation-review 409 issue list.
 */
class ApiExceptionHandlerTest {

    private HttpServletRequest request(String uri) {
        HttpServletRequest request = Mockito.mock(HttpServletRequest.class);
        when(request.getRequestURI()).thenReturn(uri);
        return request;
    }

    private HttpServletRequest request(String uri, String headerName, String headerValue) {
        HttpServletRequest request = request(uri);
        when(request.getHeader(headerName)).thenReturn(headerValue);
        return request;
    }

    @SuppressWarnings("unchecked")
    private List<Map<String, String>> errorsOf(ProblemDetail detail) {
        return (List<Map<String, String>>) detail.getProperties().get("errors");
    }

    @Test
    void apiExceptionCarriesIssuesAndEnglishForNonPlatformCallers() {
        ApiExceptionHandler handler = new ApiExceptionHandler();
        ApiException exception = ApiException.validation("THING_INVALID", "Thing is invalid",
                List.of(FieldIssue.of("name", "REQUIRED", "error.field.invalid")));

        ResponseEntity<ProblemDetail> response = handler.handleApi(exception,
                request("/api/v1/workshop/jobs"));
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY, response.getStatusCode());
        ProblemDetail detail = response.getBody();
        assertEquals("THING_INVALID", detail.getProperties().get("code"));
        assertEquals("error.validation.failed", detail.getProperties().get("messageKey"));
        assertEquals("Thing is invalid", detail.getDetail());
        assertEquals("Thing is invalid", detail.getProperties().get("messageEn"));
        assertEquals("https://truereport.example/problems/thing_invalid",
                detail.getType().toString());
        List<Map<String, String>> errors = errorsOf(detail);
        assertEquals(1, errors.size());
        assertEquals("name", errors.get(0).get("field"));
        assertEquals("REQUIRED", errors.get(0).get("code"));
        assertEquals(errors, detail.getProperties().get("fieldErrors"));
    }

    @Test
    void apiExceptionForPlatformAdminOmitsEnglishCopies() {
        ApiExceptionHandler handler = new ApiExceptionHandler();
        ApiException exception = ApiException.validation("THING_INVALID", "Thing is invalid",
                List.of(FieldIssue.of("name", "REQUIRED", "error.field.invalid")));

        ResponseEntity<ProblemDetail> byUri = handler.handleApi(exception,
                request("/api/v1/platform/master/categories"));
        assertNull(byUri.getBody().getProperties().get("messageEn"));
        assertTrue(errorsOf(byUri.getBody()).get(0).get("messageEn") == null
                        || !errorsOf(byUri.getBody()).get(0).containsKey("messageEn"),
                "platform callers get no messageEn copies");

        ResponseEntity<ProblemDetail> byHeader = handler.handleApi(exception,
                request("/api/v1/workshop/jobs", "X-Client", "platform_admin"));
        assertNull(byHeader.getBody().getProperties().get("messageEn"));
    }

    @Test
    void localizedDetailComesFromMessageSourceForNonPlatform() {
        MessageSource messages = Mockito.mock(MessageSource.class);
        when(messages.getMessage(eq("error.validation.failed"), eq(null), eq(Locale.ENGLISH)))
                .thenReturn("Validation failed (en)");
        when(messages.getMessage(eq("error.validation.failed"), eq(null),
                eq(Locale.forLanguageTag("ar")))).thenReturn("Validation failed (ar)");
        ApiExceptionHandler handler = new ApiExceptionHandler(messages, null);
        ApiException exception = ApiException.validation("THING_INVALID", "fallback en", List.of());

        ResponseEntity<ProblemDetail> response = handler.handleApi(exception,
                request("/api/v1/workshop/jobs", "Accept-Language", "ar"));
        assertEquals("Validation failed (ar)", response.getBody().getDetail());
        assertEquals("Validation failed (en)", response.getBody().getProperties().get("messageEn"));
        assertTrue(response.getBody().getProperties().get("errors") == null,
                "no issues -> no errors property");
    }

    @Test
    void beanValidationFailuresMapToFieldErrors() {
        ApiExceptionHandler handler = new ApiExceptionHandler();
        BeanPropertyBindingResult binding = new BeanPropertyBindingResult(new Object(), "bean");
        FieldError fieldError = new FieldError("bean", "name", "bad", true,
                new String[]{"NotBlank"}, null, "must not be blank");
        binding.addError(fieldError);
        MethodArgumentNotValidException exception =
                new MethodArgumentNotValidException(Mockito.mock(org.springframework.core.MethodParameter.class), binding);

        ResponseEntity<ProblemDetail> response = handler.handleValidation(exception,
                request("/api/v1/workshop/jobs"));
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY, response.getStatusCode());
        assertEquals("VALIDATION_FAILED", response.getBody().getProperties().get("code"));
        List<Map<String, String>> errors = errorsOf(response.getBody());
        assertEquals(1, errors.size());
        assertEquals("name", errors.get(0).get("field"));
        assertEquals(fieldError.getCode(), errors.get(0).get("code"));
        assertEquals("error.field.invalid", errors.get(0).get("messageKey"));
    }

    @Test
    void notFoundIllegalArgumentAndDataIntegrityMappings() {
        ApiExceptionHandler handler = new ApiExceptionHandler();
        HttpServletRequest req = request("/api/v1/workshop/jobs/1");

        ResponseEntity<ProblemDetail> notFound = handler.handleNotFound(
                new NoResourceFoundException(org.springframework.http.HttpMethod.GET,
                        "/missing", "missing"), req);
        assertEquals(HttpStatus.NOT_FOUND, notFound.getStatusCode());
        assertEquals("NOT_FOUND", notFound.getBody().getProperties().get("code"));

        ResponseEntity<ProblemDetail> illegal = handler.handleIllegalArgument(
                new IllegalArgumentException("bad"), req);
        assertEquals(HttpStatus.BAD_REQUEST, illegal.getStatusCode());
        assertEquals("BAD_REQUEST", illegal.getBody().getProperties().get("code"));
        assertEquals("Invalid request", illegal.getBody().getDetail());

        ResponseEntity<ProblemDetail> integrity = handler.handleDataIntegrity(
                new org.springframework.dao.DataIntegrityViolationException("dup"), req);
        assertEquals(HttpStatus.CONFLICT, integrity.getStatusCode());
        assertEquals("DATA_INTEGRITY_VIOLATION", integrity.getBody().getProperties().get("code"));
    }

    @Test
    void multipartFailuresUseStandardEnvelope() {
        ApiExceptionHandler handler = new ApiExceptionHandler();
        HttpServletRequest req = request("/api/v1/technician/jobs/1/evidence/init");

        ResponseEntity<ProblemDetail> tooLarge = handler.handleUploadTooLarge(
                new MaxUploadSizeExceededException(1024), req);
        assertEquals(HttpStatus.PAYLOAD_TOO_LARGE, tooLarge.getStatusCode());
        assertEquals("UPLOAD_TOO_LARGE", tooLarge.getBody().getProperties().get("code"));

        ResponseEntity<ProblemDetail> badMultipart = handler.handleBadMultipart(
                new MultipartException("boom"), req);
        assertEquals(HttpStatus.BAD_REQUEST, badMultipart.getStatusCode());
        assertEquals("BAD_MULTIPART", badMultipart.getBody().getProperties().get("code"));

        ResponseEntity<ProblemDetail> missingPart = handler.handleBadMultipart(
                new MissingServletRequestPartException("file"), req);
        assertEquals(HttpStatus.BAD_REQUEST, missingPart.getStatusCode());
        assertEquals("BAD_MULTIPART", missingPart.getBody().getProperties().get("code"));
    }

    @Test
    void translationReviewRequiredAggregatesIssues() {
        ApiExceptionHandler handler = new ApiExceptionHandler();
        TranslationReviewRequiredException exception = new TranslationReviewRequiredException(List.of(
                new TranslationReviewRequiredException.Issue("ITEM", "v1", "standardSpec", "es", "MISSING"),
                new TranslationReviewRequiredException.Issue("ISSUE_FIELD", "f1", "label", "ar", "PENDING_REVIEW")));

        ResponseEntity<ProblemDetail> response = handler.handleTranslationReviewRequired(
                exception, request("/api/v1/platform/master/items"));
        assertEquals(HttpStatus.CONFLICT, response.getStatusCode());
        ProblemDetail detail = response.getBody();
        assertEquals("TRANSLATION_REVIEW_REQUIRED", detail.getProperties().get("code"));
        List<Map<String, String>> issues = errorsOf(detail);
        assertEquals(2, issues.size());
        assertEquals("MISSING", issues.get(0).get("state"));
        assertEquals("PENDING_REVIEW", issues.get(1).get("state"));
        assertEquals("ITEM", issues.get(0).get("entityType"));
        assertEquals(issues, detail.getProperties().get("translationIssues"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void translationCoverageIssuesCarryCoveredAndRequiredAdditively() {
        ApiExceptionHandler handler = new ApiExceptionHandler();
        TranslationReviewRequiredException exception = new TranslationReviewRequiredException(List.of(
                new TranslationReviewRequiredException.Issue("CATEGORY", "c1", "name", "es",
                        "MISSING", 0, 1)));

        ResponseEntity<ProblemDetail> response = handler.handleTranslationReviewRequired(
                exception, request("/api/v1/platform/master/categories"));
        assertEquals(HttpStatus.CONFLICT, response.getStatusCode());
        ProblemDetail detail = response.getBody();
        assertEquals("TRANSLATION_REVIEW_REQUIRED", detail.getProperties().get("code"));
        List<Map<String, Object>> issues =
                (List<Map<String, Object>>) detail.getProperties().get("errors");
        assertEquals(1, issues.size());
        // Old keys unchanged; coverage keys are additive.
        assertEquals("CATEGORY", issues.get(0).get("entityType"));
        assertEquals("MISSING", issues.get(0).get("state"));
        assertEquals(0, issues.get(0).get("covered"));
        assertEquals(1, issues.get(0).get("required"));
        assertEquals(issues, detail.getProperties().get("translationIssues"));
    }
}
