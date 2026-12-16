package com.truereport.shared.taxonomy;

import java.util.List;

/**
 * M2-02 canonical report statuses: the generation-job axis
 * {@code report_generation_jobs.status} (QUEUED, GENERATING, READY,
 * FAILED; V10 CHECK) plus PENDING from the clean document axis
 * {@code platform_report_documents.status} (PENDING, GENERATING,
 * READY, FAILED; V105 CHECK) — harvested union.
 */
public final class ReportStatuses {

    public static final String QUEUED = "QUEUED";
    public static final String PENDING = "PENDING";
    public static final String GENERATING = "GENERATING";
    public static final String READY = "READY";
    public static final String FAILED = "FAILED";

    public static final List<String> ALL = List.of(
            QUEUED, PENDING, GENERATING, READY, FAILED);

    private ReportStatuses() {
    }
}
