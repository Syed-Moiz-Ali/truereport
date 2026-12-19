package com.truereport.templates.api;

import com.truereport.templates.TemplateStageView;

import java.util.List;
import java.util.UUID;

public record TemplateVersionViewDto(
        UUID id,
        int versionNo,
        String status,
        String publishedAt,
        List<TemplateCategoryViewDto> categories,
        List<TemplateItemViewDto> items,
        // TPL4-01: ordered stage list (empty = no stages). Item assignments are
        // inside each stage's itemVersionIds; T-10 groups by them later.
        List<TemplateStageView> stages
) {
    /** Compatibility constructor for callers that predate stages. */
    public TemplateVersionViewDto(UUID id, int versionNo, String status, String publishedAt,
                                  List<TemplateCategoryViewDto> categories,
                                  List<TemplateItemViewDto> items) {
        this(id, versionNo, status, publishedAt, categories, items, List.of());
    }
}
