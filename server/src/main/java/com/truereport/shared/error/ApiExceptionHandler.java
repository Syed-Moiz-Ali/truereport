package com.truereport.shared.error;

import com.truereport.shared.web.RequestIdFilter;
import com.truereport.shared.web.RequestLogContext;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.MDC;
import org.springframework.context.MessageSource;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.multipart.MultipartException;
import org.springframework.web.multipart.support.MissingServletRequestPartException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.net.URI;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

@RestControllerAdvice
@org.springframework.core.annotation.Order(org.springframework.core.Ordered.HIGHEST_PRECEDENCE)
public class ApiExceptionHandler {

    private static final Locale ENGLISH = Locale.ENGLISH;
    private static final String CLIENT_HEADER = "X-Client";
    private static final String PLATFORM_ADMIN_CLIENT = "platform_admin";

    private final MessageSource messageSource;
    private final org.springframework.web.servlet.LocaleResolver localeResolver;
    private final MeterRegistry meterRegistry;
    private final ErrorTrackingService errorTracking;

    /** Kept for plain unit tests that instantiate the handler directly. */
    public ApiExceptionHandler() {
        this(null, null, null, null);
    }

    /** Kept for plain unit tests that need i18n only. */
    public ApiExceptionHandler(MessageSource messageSource,
                               org.springframework.web.servlet.LocaleResolver localeResolver) {
        this(messageSource, localeResolver, null, null);
    }

    @org.springframework.beans.factory.annotation.Autowired
    public ApiExceptionHandler(MessageSource messageSource,
                               org.springframework.web.servlet.LocaleResolver localeResolver,
                               MeterRegistry meterRegistry,
                               ErrorTrackingService errorTracking) {
        this.messageSource = messageSource;
        this.localeResolver = localeResolver;
        this.meterRegistry = meterRegistry;
        this.errorTracking = errorTracking;
    }

    @ExceptionHandler(com.truereport.shared.i18n.TranslationReviewRequiredException.class)
    public ResponseEntity<ProblemDetail> handleTranslationReviewRequired(
            com.truereport.shared.i18n.TranslationReviewRequiredException exception,
            HttpServletRequest request) {
        String messageEn = "Safety-critical translations must be reviewed before publishing";
        ProblemDetail detail = problem(HttpStatus.CONFLICT, "TRANSLATION_REVIEW_REQUIRED",
                "error.translation.reviewRequired", messageEn, messageEn, request);
        List<Map<String, Object>> issues = new ArrayList<>();
        for (com.truereport.shared.i18n.TranslationReviewRequiredException.Issue issue
                : exception.issues()) {
            Map<String, Object> mapped = new LinkedHashMap<>();
            mapped.put("entityType", issue.entityType());
            mapped.put("entityId", issue.entityId());
            mapped.put("field", issue.field());
            mapped.put("lang", issue.lang());
            mapped.put("reason", issue.reason());
            // FIX.3/D-FF-04: aggregate blockers carry their state explicitly
            // (MISSING / PENDING_REVIEW / STALE) alongside the legacy reason.
            mapped.put("state", issue.reason());
            // L3-02: publish coverage blockers add that language's reviewed
            // coverage; older entries keep exactly their previous keys.
            if (issue.covered() != null && issue.required() != null) {
                mapped.put("covered", issue.covered());
                mapped.put("required", issue.required());
            }
            if (issue.nextAction() != null) {
                mapped.put("nextAction", issue.nextAction());
            }
            issues.add(mapped);
        }
        detail.setProperty("translationIssues", issues);
        detail.setProperty("errors", issues);
        return ResponseEntity.status(HttpStatus.CONFLICT).body(detail);
    }

    @ExceptionHandler(ApiException.class)
    public ResponseEntity<ProblemDetail> handleApi(ApiException exception, HttpServletRequest request) {
        Locale requested = resolveLocale(request);
        boolean platformAdmin = isPlatformAdmin(request);
        String messageEn = resolve(exception.messageKey(), ENGLISH, exception.getMessage());
        String detailText = platformAdmin
                ? messageEn
                : resolve(exception.messageKey(), requested, exception.getMessage());

        ProblemDetail detail = problem(exception.status(), exception.code(), exception.messageKey(),
                detailText, messageEn, request);
        if (!exception.issues().isEmpty()) {
            List<Map<String, String>> errors = new ArrayList<>();
            for (FieldIssue issue : exception.issues()) {
                String issueEn = issue.messageEn() != null
                        ? issue.messageEn()
                        : resolve(issue.messageKey(), ENGLISH, issue.code());
                Map<String, String> mapped = new LinkedHashMap<>();
                mapped.put("field", issue.field());
                mapped.put("code", issue.code());
                mapped.put("messageKey", issue.messageKey());
                if (issue.detail() != null) {
                    // M1-05: machine-usable hint (e.g. suggested free slug) - additive.
                    mapped.put("detail", issue.detail());
                }
                if (!platformAdmin) {
                    mapped.put("messageEn", issueEn);
                }
                errors.add(mapped);
            }
            detail.setProperty("errors", errors);
            detail.setProperty("fieldErrors", errors);
        }
        exception.properties().forEach(detail::setProperty);
        if (exception.status().is5xxServerError()) {
            recordServerError(exception, request, exception.code(), exception.status().value());
        }
        return ResponseEntity.status(exception.status()).body(detail);
    }

    /**
     * M6-08: method security throws inside the dispatcher, and the catch-all
     * below must not turn that into a 500. Rethrowing lets
     * ExceptionTranslationFilter (outside the dispatcher) produce the usual
     * 401/403 envelope exactly as before this handler existed.
     */
    @ExceptionHandler({org.springframework.security.access.AccessDeniedException.class,
            org.springframework.security.core.AuthenticationException.class})
    public void rethrowSecurityException(RuntimeException exception) {
        throw exception;
    }

    /**
     * M6-08: unhandled failures get one bounded ProblemDetail, a
     * {@code truereport.errors} counter sample and an error-tracking event.
     * Spring MVC exceptions (405, 415, ...) keep their own status and body.
     */
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ProblemDetail> handleUnexpected(Exception exception,
                                                          HttpServletRequest request) {
        if (exception instanceof org.springframework.web.ErrorResponse errorResponse) {
            org.springframework.http.HttpStatusCode status = errorResponse.getStatusCode();
            if (status.is5xxServerError()) {
                recordServerError(exception, request, "INTERNAL_ERROR", status.value());
            }
            return ResponseEntity.status(status).body(errorResponse.getBody());
        }
        recordServerError(exception, request, "INTERNAL_ERROR",
                HttpStatus.INTERNAL_SERVER_ERROR.value());
        Locale requested = resolveLocale(request);
        boolean platformAdmin = isPlatformAdmin(request);
        String messageEn = resolve("error.internal", ENGLISH, "Internal server error");
        ProblemDetail detail = problem(HttpStatus.INTERNAL_SERVER_ERROR, "INTERNAL_ERROR",
                "error.internal",
                platformAdmin ? messageEn : resolve("error.internal", requested, messageEn),
                messageEn, request);
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(detail);
    }

    /**
     * One meter sample and one tracked error for a 5xx. Tags are bounded:
     * {@code code} is a server constant and {@code path} is the handler
     * template (never a concrete URI with ids).
     */
    private void recordServerError(Throwable error, HttpServletRequest request, String code,
                                   int status) {
        String path = RequestLogContext.pathTemplate(request);
        if (meterRegistry != null) {
            meterRegistry.counter("truereport.errors", "code", code, "path", path).increment();
        }
        if (errorTracking != null) {
            errorTracking.capture(error, new ErrorTrackingService.ErrorContext(
                    code, status, path, RequestLogContext.requestId(), RequestLogContext.userId()));
        }
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ProblemDetail> handleValidation(MethodArgumentNotValidException exception,
                                                          HttpServletRequest request) {
        Locale requested = resolveLocale(request);
        boolean platformAdmin = isPlatformAdmin(request);
        String messageEn = resolve("error.validation.failed", ENGLISH, "Validation failed");
        String detailText = platformAdmin
                ? messageEn
                : resolve("error.validation.failed", requested, messageEn);
        ProblemDetail detail = problem(HttpStatus.UNPROCESSABLE_ENTITY, "VALIDATION_FAILED",
                "error.validation.failed", detailText, messageEn, request);
        List<Map<String, String>> fields = exception.getBindingResult().getFieldErrors().stream()
                .map(error -> fieldError(error, messageEn, platformAdmin))
                .toList();
        detail.setProperty("fieldErrors", fields);
        detail.setProperty("errors", fields);
        return ResponseEntity.unprocessableEntity().body(detail);
    }

    @ExceptionHandler(NoResourceFoundException.class)
    public ResponseEntity<ProblemDetail> handleNotFound(NoResourceFoundException exception,
                                                        HttpServletRequest request) {
        Locale requested = resolveLocale(request);
        boolean platformAdmin = isPlatformAdmin(request);
        String messageEn = resolve("error.notFound", ENGLISH, "Not found");
        ProblemDetail detail = problem(HttpStatus.NOT_FOUND, "NOT_FOUND", "error.notFound",
                platformAdmin ? messageEn : resolve("error.notFound", requested, messageEn),
                messageEn, request);
        return ResponseEntity.status(HttpStatus.NOT_FOUND).body(detail);
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<ProblemDetail> handleIllegalArgument(IllegalArgumentException exception,
                                                               HttpServletRequest request) {
        Locale requested = resolveLocale(request);
        boolean platformAdmin = isPlatformAdmin(request);
        String messageEn = resolve("error.badRequest", ENGLISH, "Invalid request");
        ProblemDetail detail = problem(HttpStatus.BAD_REQUEST, "BAD_REQUEST", "error.badRequest",
                platformAdmin ? messageEn : resolve("error.badRequest", requested, messageEn),
                messageEn, request);
        return ResponseEntity.badRequest().body(detail);
    }

    @ExceptionHandler(org.springframework.dao.DataIntegrityViolationException.class)
    public ResponseEntity<ProblemDetail> handleDataIntegrity(
            org.springframework.dao.DataIntegrityViolationException exception,
            HttpServletRequest request) {
        Locale requested = resolveLocale(request);
        boolean platformAdmin = isPlatformAdmin(request);
        String messageEn = resolve("error.dataIntegrity", ENGLISH, "The change violates a data constraint");
        ProblemDetail detail = problem(HttpStatus.CONFLICT, "DATA_INTEGRITY_VIOLATION",
                "error.dataIntegrity",
                platformAdmin ? messageEn : resolve("error.dataIntegrity", requested, messageEn),
                messageEn, request);
        return ResponseEntity.status(HttpStatus.CONFLICT).body(detail);
    }

    /**
     * FIX.3/A-FF-04: multipart failures (malformed body, wrong content type,
     * missing parts) must use the standard ProblemDetail envelope — never
     * Spring's default 500 shape. Oversized uploads map to 413.
     */
    @ExceptionHandler(MaxUploadSizeExceededException.class)
    public ResponseEntity<ProblemDetail> handleUploadTooLarge(
            MaxUploadSizeExceededException exception,
            HttpServletRequest request) {
        return multipartProblem(HttpStatus.PAYLOAD_TOO_LARGE, "UPLOAD_TOO_LARGE",
                "error.multipart.tooLarge", "The upload is too large.", request);
    }

    @ExceptionHandler({MultipartException.class, MissingServletRequestPartException.class})
    public ResponseEntity<ProblemDetail> handleBadMultipart(
            Exception exception,
            HttpServletRequest request) {
        return multipartProblem(HttpStatus.BAD_REQUEST, "BAD_MULTIPART",
                "error.multipart.badRequest",
                "The upload could not be read. Send it again as multipart form data.",
                request);
    }

    private ResponseEntity<ProblemDetail> multipartProblem(HttpStatus status, String code,
                                                           String messageKey, String fallback,
                                                           HttpServletRequest request) {
        Locale requested = resolveLocale(request);
        boolean platformAdmin = isPlatformAdmin(request);
        String messageEn = resolve(messageKey, ENGLISH, fallback);
        ProblemDetail detail = problem(status, code, messageKey,
                platformAdmin ? messageEn
                        : resolve(messageKey, requested, messageEn),
                messageEn, request);
        return ResponseEntity.status(status).body(detail);
    }

    private Map<String, String> fieldError(FieldError error, String messageEn,
                                           boolean platformAdmin) {
        Map<String, String> mapped = new LinkedHashMap<>();
        mapped.put("field", error.getField());
        mapped.put("code", error.getCode() == null ? "INVALID" : error.getCode());
        mapped.put("messageKey", "error.field.invalid");
        if (!platformAdmin) {
            mapped.put("messageEn", messageEn);
        }
        return mapped;
    }

    private ProblemDetail problem(HttpStatus status, String code, String messageKey,
                                  String detailText, String messageEn,
                                  HttpServletRequest request) {
        ProblemDetail detail = ProblemDetail.forStatusAndDetail(status, detailText);
        detail.setType(URI.create("https://truereport.example/problems/" + code.toLowerCase()));
        detail.setTitle(status.getReasonPhrase());
        detail.setInstance(URI.create(request.getRequestURI()));
        detail.setProperty("code", code);
        detail.setProperty("messageKey", messageKey);
        if (!isPlatformAdmin(request)) {
            detail.setProperty("messageEn", messageEn);
        }
        detail.setProperty("traceId", MDC.get(RequestIdFilter.MDC_KEY));
        return detail;
    }

    private boolean isPlatformAdmin(HttpServletRequest request) {
        String uri = request.getRequestURI();
        if (uri != null && uri.startsWith("/api/v1/platform/")) {
            return true;
        }
        String client = request.getHeader(CLIENT_HEADER);
        return PLATFORM_ADMIN_CLIENT.equalsIgnoreCase(client == null ? null : client.trim());
    }

    private Locale resolveLocale(HttpServletRequest request) {
        if (localeResolver != null) {
            try {
                Locale resolved = localeResolver.resolveLocale(request);
                if (resolved != null) {
                    return resolved;
                }
            } catch (RuntimeException ignored) {
                // fall through to the request header
            }
        }
        String header = request.getHeader("Accept-Language");
        if (header != null && !header.isBlank()) {
            String tag = header.split(",")[0].split(";")[0].trim();
            if (!tag.isBlank()) {
                return Locale.forLanguageTag(tag);
            }
        }
        return ENGLISH;
    }

    private String resolve(String key, Locale locale, String fallback) {
        if (messageSource == null || key == null) {
            return fallback;
        }
        try {
            String resolved = messageSource.getMessage(key, null, locale);
            return resolved == null || resolved.isBlank() ? fallback : resolved;
        } catch (RuntimeException ignored) {
            return fallback;
        }
    }
}
