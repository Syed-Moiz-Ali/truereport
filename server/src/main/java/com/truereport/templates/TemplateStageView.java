package com.truereport.templates;

import java.util.List;

/**
 * TPL4-01: one configured stage served on a template version (builder read)
 * or frozen into a technician checklist pin. {@code code} is stable inside
 * the version; {@code nameAr} may be null (fall back to {@code nameEn}).
 */
public record TemplateStageView(
        String id,
        String code,
        String nameEn,
        String nameAr,
        int sortOrder,
        List<String> itemVersionIds
) {
    public TemplateStageView {
        itemVersionIds = itemVersionIds == null ? List.of() : List.copyOf(itemVersionIds);
    }
}
