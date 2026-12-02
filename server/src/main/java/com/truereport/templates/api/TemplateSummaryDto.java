package com.truereport.templates.api;

import java.util.UUID;

public record TemplateSummaryDto(
        UUID id,
        String code,
        String scope,
        String name,
        String serviceType,
        String vehicleType,
        String status,
        Integer currentVersion,
        long itemCount,
        String updatedAt
) {
}
