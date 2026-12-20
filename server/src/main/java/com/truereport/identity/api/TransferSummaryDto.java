package com.truereport.identity.api;

import java.util.UUID;

/**
 * M2-06 pre-transfer review: server-visible outstanding work of the account
 * being transferred, scoped to the branch it leaves.
 *
 * <p>{@code offlineWorkMayExist} is always {@code true} by design: a
 * technician's unsynchronised jobs, assessments, evidence and ops live on the
 * device (M1-11) and are invisible to the server, so the cockpit must always
 * warn that offline work stays with the old branch and is recovered by
 * management (Q137 default: the transfer is not blocked).
 */
public record TransferSummaryDto(UUID userId, String displayName, UUID organisationId,
                                 UUID currentWorkshopId, String currentWorkshopName,
                                 long openJobs, long inProgressJobs, long pendingReviewJobs,
                                 String lastActivityAt, boolean offlineWorkMayExist) {
}
