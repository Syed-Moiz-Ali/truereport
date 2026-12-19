package com.truereport.shared.taxonomy;

import java.util.List;

/**
 * M2-02 canonical job statuses: {@code platform_jobs.status} exactly as
 * constrained by V105 and amended by V153 (harvested, not invented).
 *
 * <p>Separate axes on the same row are NOT job statuses and stay out of
 * {@link #ALL}: {@code review_status} (NOT_SUBMITTED, PENDING_REVIEW,
 * APPROVED, REJECTED), {@code publication_status} (UNPUBLISHED,
 * PUBLISHED, REVOKED — Q53 publish axis), and {@code assignment_status}
 * (INVITED, ACCEPTED, DECLINED, REVOKED; V151).
 *
 * <p><b>Decline (X-G3):</b> there is no DECLINED job status. Declining an
 * assignment invitation sets {@code assignment_status='DECLINED'} (and the
 * assignment row status likewise), clears the technician, and reverts the
 * job status to DRAFT/SCHEDULED (or IN_PROGRESS when already started) —
 * see {@code TechnicianStore.declineAssignment}.
 *
 * <p><b>Acknowledge (X-G4):</b> acknowledging receipt is not a status
 * either. It stamps {@code acknowledged_at}/{@code acknowledged_by}
 * (V153), is allowed only from APPROVED/PUBLISHED, and is required before
 * CLOSE — see {@code WorkshopJobAdminService.acknowledge}.
 *
 * <p>Legacy {@code InspectionJob} values READY_TO_FINALIZE/FINALIZED and
 * the client-side COMPLETED bucket are not canonical: COMPLETED is
 * {@code platform_jobs.assessment_state}, never {@code status} (X-G2).
 * Legacy values retire with the legacy path in M2-05.
 */
public final class JobStatuses {

    public static final String DRAFT = "DRAFT";
    public static final String SCHEDULED = "SCHEDULED";
    public static final String ASSIGNED = "ASSIGNED";
    public static final String IN_PROGRESS = "IN_PROGRESS";
    public static final String PENDING_REVIEW = "PENDING_REVIEW";
    public static final String APPROVED = "APPROVED";
    public static final String PUBLISHED = "PUBLISHED";
    public static final String REJECTED = "REJECTED";
    public static final String CANCELLED = "CANCELLED";
    public static final String CLOSED = "CLOSED";

    public static final List<String> ALL = List.of(
            DRAFT, SCHEDULED, ASSIGNED, IN_PROGRESS, PENDING_REVIEW,
            APPROVED, PUBLISHED, REJECTED, CANCELLED, CLOSED);

    /**
     * TPL3-02: in-flight statuses - a job that still consumes its template.
     * The complement of this list in {@link #ALL} is terminal (decided or
     * closed); template usage counts read this list so "in use" has one
     * definition.
     */
    public static final List<String> OPEN = List.of(
            DRAFT, SCHEDULED, ASSIGNED, IN_PROGRESS, PENDING_REVIEW);

    private JobStatuses() {
    }
}
