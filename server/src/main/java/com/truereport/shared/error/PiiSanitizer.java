package com.truereport.shared.error;

import java.util.regex.Pattern;

/**
 * M6-08: masks personal or credential-bearing data before a string leaves the
 * process in an error log or an error-tracking payload. Backend logs never
 * include request bodies or headers, so this is the last line of defence for
 * exception messages and any field copied from a request.
 */
public final class PiiSanitizer {

    static final String REDACTED = "[redacted]";

    private static final Pattern EMAIL =
            Pattern.compile("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}");
    private static final Pattern BEARER =
            Pattern.compile("(?i)\\b(bearer)\\s+[A-Za-z0-9._~+/=-]+");
    private static final Pattern JWT =
            Pattern.compile("\\beyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+");
    private static final Pattern SECRET_PAIR = Pattern.compile(
            "(?i)\\b(password|passwd|pwd|secret|token|api[_-]?key|authorization|access[_-]?token|refresh[_-]?token)"
                    + "(\\s*[=:]\\s*)([^\\s,;&'\"\\]}]+)");
    private static final int MAX_LENGTH = 500;

    private PiiSanitizer() {
    }

    /** Masks emails, bearer tokens, JWTs and {@code key=value} secrets, then bounds the length. */
    public static String sanitize(String value) {
        if (value == null) {
            return null;
        }
        String result = EMAIL.matcher(value).replaceAll(REDACTED);
        result = JWT.matcher(result).replaceAll(REDACTED);
        result = BEARER.matcher(result).replaceAll("$1 " + REDACTED);
        result = SECRET_PAIR.matcher(result).replaceAll("$1$2" + REDACTED);
        return result.length() <= MAX_LENGTH ? result : result.substring(0, MAX_LENGTH) + "...";
    }

    /**
     * Copy of the throwable with every message (cause and suppressed chain
     * included) masked, so the stack trace logged for a 5xx cannot leak an
     * email or a credential embedded in an exception message. Class names and
     * stack frames are preserved for diagnosis.
     */
    public static Throwable sanitize(Throwable error) {
        if (error == null) {
            return null;
        }
        RuntimeException copy = new RuntimeException(
                error.getClass().getName() + ": " + sanitize(error.getMessage()),
                sanitize(error.getCause()));
        copy.setStackTrace(error.getStackTrace());
        for (Throwable suppressed : error.getSuppressed()) {
            copy.addSuppressed(sanitize(suppressed));
        }
        return copy;
    }
}
