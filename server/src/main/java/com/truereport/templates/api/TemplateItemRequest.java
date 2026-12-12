package com.truereport.templates.api;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

public record TemplateItemRequest(
        @NotNull UUID masterItemVersionId,
        Integer sortOrder
) {
}
