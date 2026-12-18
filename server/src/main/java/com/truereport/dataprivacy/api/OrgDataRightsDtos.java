package com.truereport.dataprivacy.api;

/** M6-09 org data-rights request/response shapes. */
public final class OrgDataRightsDtos {

    private OrgDataRightsDtos() {
    }

    public record ExportRequest(String reason) {
    }

    public record ExportDto(String id, String status, String createdAt, String completedAt,
                            String expiresAt, Long bytes, Integer entryCount,
                            String downloadPath, String failureReason) {
    }

    public record DeleteRequest(String reason) {
    }

    public record DeleteRequestDto(String id, String organisationId, String status,
                                   String reason, String createdAt, String confirmedAt) {
    }

    public record ConfirmDeleteRequest(String confirmSlug) {
    }
}
