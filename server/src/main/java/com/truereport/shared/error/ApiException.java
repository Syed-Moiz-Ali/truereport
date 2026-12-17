package com.truereport.shared.error;

import org.springframework.http.HttpStatus;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public class ApiException extends RuntimeException {

    private final HttpStatus status;
    private final String code;
    private final String messageKey;
    private final List<FieldIssue> issues;
    /** Additive machine-readable payload (M3-02: billing usage {limit, used, planCode}). */
    private final Map<String, Object> properties = new LinkedHashMap<>();

    public ApiException(HttpStatus status, String code, String messageKey, String message) {
        this(status, code, messageKey, message, List.of());
    }

    public ApiException(HttpStatus status, String code, String messageKey, String message,
                        List<FieldIssue> issues) {
        this(status, code, messageKey, message, issues, null);
    }

    public ApiException(HttpStatus status, String code, String messageKey, String message,
                        List<FieldIssue> issues, Throwable cause) {
        super(message, cause);
        this.status = status;
        this.code = code;
        this.messageKey = messageKey;
        this.issues = issues == null ? List.of() : List.copyOf(issues);
    }

    public HttpStatus status() {
        return status;
    }

    public String code() {
        return code;
    }

    public String messageKey() {
        return messageKey;
    }

    public List<FieldIssue> issues() {
        return issues;
    }

    /** Adds one property to the problem response body; returns this for chaining. */
    public ApiException property(String key, Object value) {
        properties.put(key, value);
        return this;
    }

    public Map<String, Object> properties() {
        return properties;
    }

    public static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", "error.notFound", "Not found");
    }

    public static ApiException forbidden() {
        return new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN", "error.forbidden", "Forbidden");
    }

    public static ApiException unauthorized(String code, String message) {
        return new ApiException(HttpStatus.UNAUTHORIZED, code, "error.unauthorized", message);
    }

    public static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, "error.conflict", message);
    }

    public static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, "error.validation.failed", message);
    }

    public static ApiException validation(String code, String message, List<FieldIssue> issues) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, "error.validation.failed",
                message, issues);
    }

    public static ApiException versionConflict(String message) {
        return new ApiException(HttpStatus.CONFLICT, "VERSION_CONFLICT", "error.versionConflict", message);
    }
}
