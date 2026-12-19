package com.truereport.templates;

import java.util.List;

/**
 * TPL4-01: one stage in a template-version stage configuration request.
 *
 * <p>{@code id} is the server id of an existing stage of the same version
 * (rename/reorder keep the stage and its generated code); leave it null to
 * create a stage. {@code code} is never a request field - the server derives
 * it from {@code nameEn} (automatic-identifier decision). {@code nameAr} is
 * optional and falls back to {@code nameEn} when served in Arabic.
 * {@code itemVersionIds} are the master item versions assigned to the stage;
 * an item may appear in at most one stage. {@code sortOrder} is optional -
 * the server normalises it to the list position.</p>
 *
 * <p>TPL4-02: {@code prerequisiteStageCode} optionally names another stage of
 * the same version that must be complete before this stage's items are
 * executable (road-test safety, templates-redesign.md §G.10). It references
 * the stable stage code; the validator rejects an unknown code, a self
 * reference and cycles.</p>
 */
public record TemplateStageRequest(
        String id,
        String nameEn,
        String nameAr,
        Integer sortOrder,
        List<String> itemVersionIds,
        String prerequisiteStageCode
) {
    /** Compatibility constructor for callers that predate prerequisites. */
    public TemplateStageRequest(String id, String nameEn, String nameAr, Integer sortOrder,
                                List<String> itemVersionIds) {
        this(id, nameEn, nameAr, sortOrder, itemVersionIds, null);
    }
}
