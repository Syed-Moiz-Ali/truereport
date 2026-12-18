package com.truereport.shared.i18n;

import java.util.List;

/** 409 gate failure with a machine-readable issue list. */
public class TranslationReviewRequiredException extends RuntimeException {

    /**
     * One blocker row. {@code covered}/{@code required} are only set by the
     * publish coverage gate (L3-02): they carry that language's reviewed
     * coverage at the time of the block so the console can explain it.
     * {@code nextAction} is an optional operator hint (C1-01 category
     * activation) naming what to do before retrying. Older callers keep the
     * shorter shapes.
     */
    public record Issue(String entityType, String entityId, String field, String lang,
                        String reason, Integer covered, Integer required,
                        String nextAction) {

        public Issue(String entityType, String entityId, String field, String lang,
                     String reason) {
            this(entityType, entityId, field, lang, reason, null, null, null);
        }

        public Issue(String entityType, String entityId, String field, String lang,
                     String reason, Integer covered, Integer required) {
            this(entityType, entityId, field, lang, reason, covered, required, null);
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
