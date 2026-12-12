package com.truereport.templates.api;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

public record TemplateCategoryRequest(
        @NotNull UUID categoryId,
        Integer sortOrder,
        Boolean included
) {
}
