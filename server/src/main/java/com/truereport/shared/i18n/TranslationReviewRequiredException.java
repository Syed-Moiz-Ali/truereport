package com.truereport.shared.i18n;

import java.util.List;

/** 409 gate failure with a machine-readable issue list. */
public class TranslationReviewRequiredException extends RuntimeException {

    /**
     * One blocker row. {@code covered}/{@code required} are only set by the
     * publish coverage gate (L3-02): they carry that language's reviewed
     * coverage at the time of the block so the console can explain it. Older
     * callers keep the five-argument shape.
     */
    public record Issue(String entityType, String entityId, String field, String lang,
                        String reason, Integer covered, Integer required) {

        public Issue(String entityType, String entityId, String field, String lang,
                     String reason) {
            this(entityType, entityId, field, lang, reason, null, null);
        }
    }

    private final List<Issue> issues;

    public TranslationReviewRequiredException(List<Issue> issues) {
        super("Translation review required");
        this.issues = List.copyOf(issues);
    }

    public List<Issue> issues() {
        return issues;
    }
}
