package com.truereport.templates.api;

import com.truereport.templates.TemplateStageRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.List;

public record TemplateDraftRequest(
        @NotBlank @Size(max = 200) String name,
        @Size(max = 1000) String description,
        @NotBlank @Size(max = 60) String serviceType,
        @Size(max = 60) String vehicleType,
        List<@Valid TemplateCategoryRequest> categories,
        List<@Valid TemplateItemRequest> items,
        // TPL4-01: optional stage configuration. Null keeps the stored stages
        // untouched (old clients keep working); an empty list clears them.
        List<TemplateStageRequest> stages
) {
    /** Compatibility constructor for callers that predate stages. */
    public TemplateDraftRequest(String name, String description, String serviceType,
                                String vehicleType, List<TemplateCategoryRequest> categories,
                                List<TemplateItemRequest> items) {
        this(name, description, serviceType, vehicleType, categories, items, null);
    }
}
