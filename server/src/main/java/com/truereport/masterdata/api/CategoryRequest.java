package com.truereport.masterdata.api;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Size;

import java.util.Map;

public record CategoryRequest(
        @Size(max = 80) String slug,
        @Size(max = 200) String name,
        @Size(max = 200) String labelEn,
        @Size(max = 200) String labelAr,
        Integer sortOrder,
        String status,
        @Size(max = 80) String code,
        @Size(max = 200) String nameEn,
        @Schema(description = "Legacy Arabic name; persisted as a PENDING_REVIEW translation row (FIX.3/D-FF-05).")
        @Size(max = 200) String nameAr,
        Boolean active,
        @Schema(description = "Field -> language -> text authored at create time; non-English entries persist as PENDING_REVIEW rows for the review desk.")
        Map<String, Map<String, String>> translations
) {
    public CategoryRequest(String slug, String labelEn, String labelAr, Integer sortOrder,
                           String status) {
        this(slug, null, labelEn, labelAr, sortOrder, status, null, null, null, null, null);
    }
}
