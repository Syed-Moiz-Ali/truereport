package com.truereport.templates.api;

import java.util.UUID;

public record TemplateCategoryViewDto(
        UUID categoryId,
        String categoryCode,
        String name,
        int sortOrder,
        boolean included
) {
}
