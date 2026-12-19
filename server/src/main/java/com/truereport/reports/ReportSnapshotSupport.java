package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;

/**
 * Snapshot compatibility helpers shared by the clean report path and the
 * frozen legacy service. Stateless on purpose: neither side owns the other.
 */
final class ReportSnapshotSupport {

    private ReportSnapshotSupport() {
    }

    static ReportSnapshot parse(ObjectMapper objectMapper, String snapshotJson) {
        try {
            return withSummary(objectMapper.readValue(snapshotJson, ReportSnapshot.class));
        } catch (Exception exception) {
            throw new IllegalStateException("Invalid report snapshot", exception);
        }
    }

    /**
     * Snapshots written before the summary contract shipped still need a
     * summary. Derive it from the stored coverage/findings; new snapshots carry
     * the exact score-engine figures.
     */
    static ReportSnapshot withSummary(ReportSnapshot snapshot) {
        if (snapshot == null || snapshot.summary() != null) {
            return snapshot;
        }
        int findingsCount = snapshot.keyFindings() == null ? 0 : snapshot.keyFindings().size();
        int safetyCriticalCount = snapshot.keyFindings() == null ? 0 : (int) snapshot.keyFindings()
                .stream()
                .filter(item -> "DEFECT_FOUND".equals(item.resultCode())
                        && "SAFETY_CRITICAL".equals(item.severityCode()))
                .count();
        int passedCount = snapshot.categories() == null ? 0 : (int) snapshot.categories().stream()
                .flatMap(category -> category.items().stream())
                .filter(item -> "NO_ISSUE_OBSERVED".equals(item.resultCode()))
                .count();
        ReportSnapshot.Summary summary = new ReportSnapshot.Summary(
                findingsCount, safetyCriticalCount, passedCount,
                coveragePercent(snapshot.coverage()));
        return new ReportSnapshot(
                snapshot.reportNumber(), snapshot.reportVersion(), snapshot.finalizedAt(),
                snapshot.publishedAt(), snapshot.vehicle(), snapshot.inspection(),
                snapshot.workshop(), snapshot.technician(), snapshot.customerName(),
                snapshot.coverage(), summary, snapshot.score(), snapshot.gradeCode(),
                snapshot.safetyCapApplied(), snapshot.safetyCapReason(),
                snapshot.keyFindings(), snapshot.categories(),
                snapshot.notChecked(), snapshot.limitations(), snapshot.disclaimer(),
                snapshot.verificationHash(), snapshot.language(), snapshot.stages());
    }

    private static double coveragePercent(ReportSnapshot.Coverage coverage) {
        if (coverage == null || coverage.applicable() <= 0) {
            return 0.0;
        }
        return Math.round(coverage.completed() * 1000.0 / coverage.applicable()) / 10.0;
    }
}
