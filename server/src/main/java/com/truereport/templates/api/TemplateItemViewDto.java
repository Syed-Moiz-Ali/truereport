package com.truereport.templates.api;

import java.util.List;
import java.util.UUID;

public record TemplateItemViewDto(
        UUID masterItemVersionId,
        UUID categoryId,
        int sortOrder,
        String stableCode,
        String categoryLabel,
        String label,
        String instruction,
        int versionNo,
        List<String> resultOptions,
        String severityPolicy,
        String applicability,
        List<String> reasonCodes,
        String noteRequirement,
        String evidenceRequirement,
        int minPhotos,
        List<UUID> equipmentIds,
        UUID guideImageId,
        boolean sampleData
) {
}
