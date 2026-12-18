package com.truereport.shared.retention;

import com.truereport.shared.leases.WorkerLeaseService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneOffset;

/**
 * Opt-in maintenance for legacy operational records. Zero days means retain
 * indefinitely. Current job evidence, reports, submission history and customer
 * PII are retained; this worker does not authorize their permanent removal.
 *
 * <p>The M6-05 worker lease {@value #WORKER_LEASE} is acquired and released in
 * their own short transactions ({@link WorkerLeaseService} uses
 * {@code REQUIRES_NEW}), so this class's long purge transaction never holds the
 * lease row lock. A purge that outlives the lease TTL can overlap another
 * instance; the deletes are idempotent, which is the at-least-once contract.
 */
@Service
public class RetentionService {

    private static final Logger log = LoggerFactory.getLogger(RetentionService.class);

    /** M6-05 lease unit: one retention pass per instance at a time. */
    static final String WORKER_LEASE = "retention";

    private final JdbcTemplate jdbc;
    private final WorkerLeaseService leases;
    private final boolean enabled;
    private final int revokedLinkDays;
    private final int deliveryDays;
    private final int softDeletedEvidenceDays;
    private final boolean deleteSoftDeletedEvidence;

    public RetentionService(JdbcTemplate jdbc,
                            WorkerLeaseService leases,
                            @Value("${truereport.retention.enabled:false}") boolean enabled,
                            @Value("${truereport.retention.revoked-link-days:0}") int revokedLinkDays,
                            @Value("${truereport.retention.delivery-days:0}") int deliveryDays,
                            @Value("${truereport.retention.soft-deleted-evidence-days:0}")
                            int softDeletedEvidenceDays,
                            @Value("${truereport.retention.delete-soft-deleted-evidence:false}")
                            boolean deleteSoftDeletedEvidence) {
        if (revokedLinkDays < 0 || deliveryDays < 0 || softDeletedEvidenceDays < 0) {
            throw new IllegalArgumentException("Retention periods must be zero or positive days");
        }
        this.jdbc = jdbc;
        this.leases = leases;
        this.enabled = enabled;
        this.revokedLinkDays = revokedLinkDays;
        this.deliveryDays = deliveryDays;
        this.softDeletedEvidenceDays = softDeletedEvidenceDays;
        this.deleteSoftDeletedEvidence = deleteSoftDeletedEvidence;
    }

    @Scheduled(cron = "${truereport.retention.cron:0 30 2 * * *}")
    @Transactional
    public void run() {
        if (!enabled) {
            return;
        }
        if (!leases.tryAcquire(WORKER_LEASE)) {
            return;
        }
        try {
            purge();
        } finally {
            leases.release(WORKER_LEASE);
        }
    }

    private void purge() {
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        int deliveryRows = 0;
        if (deliveryDays > 0) {
            LocalDateTime cutoff = now.minusDays(deliveryDays);
            jdbc.update("""
                    DELETE FROM delivery_webhook_events
                    WHERE delivery_request_id IN (
                        SELECT id FROM delivery_requests
                        WHERE created_at < ? AND status IN ('SENT','DELIVERED','FAILED','DEAD_LETTER')
                    )
                    """, cutoff);
            jdbc.update("""
                    DELETE FROM delivery_attempts
                    WHERE delivery_request_id IN (
                        SELECT id FROM delivery_requests
                        WHERE created_at < ? AND status IN ('SENT','DELIVERED','FAILED','DEAD_LETTER')
                    )
                    """, cutoff);
            deliveryRows = jdbc.update("""
                    DELETE FROM delivery_requests
                    WHERE created_at < ? AND status IN ('SENT','DELIVERED','FAILED','DEAD_LETTER')
                    """, cutoff);
        }
        int links = 0;
        if (revokedLinkDays > 0) {
            links = jdbc.update("""
                    DELETE FROM public_share_links
                    WHERE status = 'REVOKED' AND revoked_at < ?
                    """, now.minusDays(revokedLinkDays));
        }
        int clearedTokens = jdbc.update("""
                UPDATE evidence_assets
                SET upload_token_hash = NULL, upload_token_expires_at = NULL
                WHERE upload_status = 'PENDING' AND upload_token_expires_at < ?
                """, now);
        int softDeleted = 0;
        if (deleteSoftDeletedEvidence && softDeletedEvidenceDays > 0) {
            LocalDateTime cutoff = now.minusDays(softDeletedEvidenceDays);
            jdbc.update("""
                    DELETE FROM evidence_derivatives
                    WHERE evidence_asset_id IN (
                        SELECT id FROM evidence_assets
                        WHERE deleted_at IS NOT NULL AND deleted_at < ?
                          AND job_id NOT IN (SELECT id FROM inspection_jobs WHERE status = 'FINALIZED')
                    )
                    """, cutoff);
            softDeleted = jdbc.update("""
                    DELETE FROM evidence_assets
                    WHERE deleted_at IS NOT NULL AND deleted_at < ?
                      AND job_id NOT IN (SELECT id FROM inspection_jobs WHERE status = 'FINALIZED')
                    """, cutoff);
        }
        log.info("Retention run completed: links={}, deliveries={}, uploadTokens={}, softDeletedEvidence={}",
                links, deliveryRows, clearedTokens, softDeleted);
    }
}
