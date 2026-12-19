package com.truereport.templates;

import java.util.List;

/**
 * TPL4-01: one configured stage served on a template version (builder read)
 * or frozen into a technician checklist pin. {@code code} is stable inside
 * the version; {@code nameAr} may be null (fall back to {@code nameEn}).
 *
 * <p>TPL4-02: {@code prerequisiteStageCode} is the code of the stage that
 * must be complete first (null = no prerequisite). It is copied into drafts,
 * clones and the technician pin like every other stage field.</p>
 */
public record TemplateStageView(
        String id,
        String code,
        String nameEn,
        String nameAr,
        int sortOrder,
        List<String> itemVersionIds,
        String prerequisiteStageCode
) {
    public TemplateStageView {
        itemVersionIds = itemVersionIds == null ? List.of() : List.copyOf(itemVersionIds);
    }

    /** Compatibility constructor for callers that predate prerequisites. */
    public TemplateStageView(String id, String code, String nameEn, String nameAr, int sortOrder,
                             List<String> itemVersionIds) {
        this(id, code, nameEn, nameAr, sortOrder, itemVersionIds, null);
    }
}
