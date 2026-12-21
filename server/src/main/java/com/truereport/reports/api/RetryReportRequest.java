package com.truereport.reports.api;

/**
 * Optional body for {@code POST /api/v1/workshop/jobs/{id}/report/retry}
 * (REC-12). {@code language} asks for a NEW report version in that language;
 * omitted keeps the historical retry-failed-documents behaviour.
 */
public record RetryReportRequest(String language) {
}
