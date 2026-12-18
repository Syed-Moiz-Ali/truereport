package com.truereport.shared.retention;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
import com.truereport.shared.retention.DataRetentionPolicyStore.PolicyRow;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/**
 * M6-09 maintenance worker for operational records, generalised from the
 * original opt-in purges. Each data class is governed by
 * {@code data_retention_policy} (V187) with an optional env override
 * ({@link RetentionProperties#days}); a class runs only when its effective
 * day count is positive, zero retains forever. {@code dryRun} counts what
 * would be removed without deleting anything.
 *
 * <p>Audit events are never purged: the policy row is {@code purgeable =
 * FALSE} and the worker skips it (the audit trail is legal evidence -
 * archived, not deleted). Every real run appends one {@code RETENTION_PURGE}
 * summary row (per-class counts) to the unified audit trail; a dry run
 * records {@code RETENTION_PURGE_DRY_RUN} but changes no data.
 *
 * <p>Per-organisation retention (M6-09 §G.4): {@code evidence_retention_days}
 * overrides the evidence class for that organisation and {@code retention_hold}
 * (legal hold) blocks evidence deletion entirely. Finalized-job evidence is
 * never purged regardless.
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

    static final String PUBLIC_SHARE_LINKS = "public-share-links";
    static final String REPORT_DOCUMENTS = "report-documents";
    static final String DELIVERY_RECORDS = "delivery-records";
    static final String AUDIT_EVENTS = "audit-events";
    static final String SYNC_CONFLICTS = "sync-conflicts";
    static final String WEBHOOK_DELIVERIES = "webhook-deliveries";
    static final String IDEMPOTENCY_KEYS = "idempotency-keys";
    static final String NOTIFICATION_INBOX = "notification-inbox";
    static final String RATE_LIMIT_BUCKETS = "rate-limit-buckets";
    static final String SSO_LOGIN_STATES = "sso-login-states";
    static final String EXPIRED_REFRESH_TOKENS = "expired-refresh-tokens";
    static final String WORKER_LEASES = "worker-leases";
    static final String SOFT_DELETED_EVIDENCE = "soft-deleted-evidence";

    /** Order is the summary/log order; audit-events is included so it is visibly skipped. */
    private static final List<String> PURGE_ORDER = List.of(
            PUBLIC_SHARE_LINKS, REPORT_DOCUMENTS, DELIVERY_RECORDS, AUDIT_EVENTS,
            SYNC_CONFLICTS, WEBHOOK_DELIVERIES, IDEMPOTENCY_KEYS, NOTIFICATION_INBOX,
            RATE_LIMIT_BUCKETS, SSO_LOGIN_STATES, EXPIRED_REFRESH_TOKENS, WORKER_LEASES,
            SOFT_DELETED_EVIDENCE);

    private static final String EXPIRED_UPLOAD_TOKENS = "expired-upload-tokens";

    private final JdbcTemplate jdbc;
    private final WorkerLeaseService leases;
    private final DataRetentionPolicyStore policies;
    private final RetentionProperties properties;
    private final FieldAuditService audit;

    public RetentionService(JdbcTemplate jdbc, WorkerLeaseService leases,
                            DataRetentionPolicyStore policies, RetentionProperties properties,
                            FieldAuditService audit) {
        this.jdbc = jdbc;
        this.leases = leases;
        this.policies = policies;
        this.properties = properties;
        this.audit = audit;
    }

    @Scheduled(cron = "${truereport.retention.cron:0 30 2 * * *}")
    @Transactional
    public void run() {
        if (!properties.enabled()) {
            return;
        }
        if (!leases.tryAcquire(WORKER_LEASE)) {
            return;
        }
        try {
            runOnce();
        } finally {
            leases.release(WORKER_LEASE);
        }
    }

    /**
     * One purge pass; package-visible entry point for tests and the scheduler.
     * Returns the per-class counts (matched rows in dry-run mode, removed rows
     * otherwise).
     */
    @Transactional
    public Map<String, Integer> runOnce() {
        LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);
        Map<String, PolicyRow> policy = policies.all();
        Map<String, Integer> counts = new TreeMap<>();
        counts.put(EXPIRED_UPLOAD_TOKENS, clearExpiredUploadTokens(now));
        for (String dataClass : PURGE_ORDER) {
            counts.put(dataClass, purgeClass(dataClass, policy, now));
        }
        recordSummary(counts);
        log.info("Retention run completed (dryRun={}): {}", properties.dryRun(), counts);
        return counts;
    }

    private int purgeClass(String dataClass, Map<String, PolicyRow> policy, LocalDateTime now) {
        int days = effectiveDays(dataClass, policy);
        if (days <= 0) {
            return 0;
        }
        return purge(dataClass, now.minusDays(days), now);
    }

    private int effectiveDays(String dataClass, Map<String, PolicyRow> policy) {
        PolicyRow row = policy.get(dataClass);
        if (row != null && !row.purgeable()) {
            // Audit events and any other non-purgeable class are archived, never deleted.
            return 0;
        }
        int override = properties.overrideDays(dataClass);
        if (override >= 0) {
            return override;
        }
        if (row == null || row.retentionDays() == null) {
            return 0;
        }
        return row.retentionDays();
    }

    private int purge(String dataClass, LocalDateTime cutoff, LocalDateTime now) {
        return switch (dataClass) {
            case PUBLIC_SHARE_LINKS -> purgePublicShareLinks(cutoff);
            case REPORT_DOCUMENTS -> purgeReportDocuments(cutoff);
            case DELIVERY_RECORDS -> purgeDeliveryRecords(cutoff);
            case SYNC_CONFLICTS -> purgeRows("platform_sync_conflicts",
                    "state = 'RESOLVED' AND resolved_at < ?", cutoff);
            case WEBHOOK_DELIVERIES -> purgeRows("webhook_deliveries",
                    "status IN ('SENT', 'FAILED', 'DEAD') AND created_at < ?", cutoff);
            case IDEMPOTENCY_KEYS -> purgeRows("platform_idempotency_keys", "created_at < ?", cutoff)
                    + purgeRows("account_idempotency_keys", "created_at < ?", cutoff);
            case NOTIFICATION_INBOX -> purgeRows("platform_notifications",
                    "read_at IS NOT NULL AND read_at < ?", cutoff);
            case RATE_LIMIT_BUCKETS -> purgeRows("rate_limit_buckets", "expires_at < ?", now);
            case SSO_LOGIN_STATES -> purgeRows("sso_login_states",
                    "(consumed_at IS NOT NULL AND consumed_at < ?)"
                            + " OR (consumed_at IS NULL AND expires_at < ?)",
                    cutoff, cutoff);
            case EXPIRED_REFRESH_TOKENS -> purgeRows("refresh_tokens",
                    "expires_at < ? OR (revoked_at IS NOT NULL AND revoked_at < ?)",
                    cutoff, cutoff);
            case WORKER_LEASES -> purgeRows("worker_leases", "expires_at < ?", cutoff);
            case SOFT_DELETED_EVIDENCE -> purgeSoftDeletedEvidence(cutoff, now);
            default -> 0;
        };
    }

    /** Counts matching rows, then deletes them unless the run is a dry run. */
    private int purgeRows(String table, String where, Object... args) {
        Integer matching = jdbc.queryForObject(
                "SELECT COUNT(*) FROM " + table + " WHERE " + where, Integer.class, args);
        int count = matching == null ? 0 : matching;
        if (count > 0 && !properties.dryRun()) {
            jdbc.update("DELETE FROM " + table + " WHERE " + where, args);
        }
        return count;
    }

    private int purgePublicShareLinks(LocalDateTime cutoff) {
        String legacyWhere = "(status = 'REVOKED' AND revoked_at < ?)"
                + " OR (status = 'PENDING_CONSENT' AND created_at < ?)";
        String platformWhere = "(status = 'REVOKED' AND revoked_at < ?)"
                + " OR (status = 'PENDING' AND created_at < ?)";
        int count = count("public_share_links", legacyWhere, cutoff, cutoff)
                + count("platform_public_links", platformWhere, cutoff, cutoff);
        if (count > 0 && !properties.dryRun()) {
            jdbc.update("DELETE FROM public_share_links WHERE " + legacyWhere, cutoff, cutoff);
            jdbc.update("DELETE FROM platform_public_links WHERE " + platformWhere, cutoff, cutoff);
        }
        return count;
    }

    /**
     * FAILED PDF derivatives only. READY documents of finalised reports are
     * legal records and stay until Q92 confirms otherwise; the snapshot they
     * were rendered from is retained regardless.
     */
    private int purgeReportDocuments(LocalDateTime cutoff) {
        return purgeRows("platform_report_documents",
                "status = 'FAILED' AND created_at < ?", cutoff);
    }

    private int purgeDeliveryRecords(LocalDateTime cutoff) {
        String where = "created_at < ? AND status IN ('SENT', 'DELIVERED', 'FAILED', 'DEAD_LETTER')";
        int count = count("delivery_requests", where, cutoff);
        if (count > 0 && !properties.dryRun()) {
            jdbc.update("""
                    DELETE FROM delivery_webhook_events
                    WHERE delivery_request_id IN (
                        SELECT id FROM delivery_requests WHERE %s)
                    """.formatted(where), cutoff);
            jdbc.update("""
                    DELETE FROM delivery_attempts
                    WHERE delivery_request_id IN (
                        SELECT id FROM delivery_requests WHERE %s)
                    """.formatted(where), cutoff);
            jdbc.update("DELETE FROM delivery_requests WHERE " + where, cutoff);
        }
        return count;
    }

    /**
     * Soft-deleted evidence on non-finalized jobs. A held organisation is
     * skipped entirely; an organisation with {@code evidence_retention_days}
     * (or, as fallback, {@code retention_days}) uses that cutoff for its
     * branches; everyone else uses the class cutoff.
     */
    private int purgeSoftDeletedEvidence(LocalDateTime defaultCutoff, LocalDateTime now) {
        int total = 0;
        List<String> handledOrgs = new ArrayList<>();
        List<Map<String, Object>> orgs = jdbc.queryForList("""
                SELECT HEX(id) AS id, evidence_retention_days, retention_days, retention_hold
                FROM organisations
                """);
        for (Map<String, Object> org : orgs) {
            String orgId = (String) org.get("id");
            if (Boolean.TRUE.equals(org.get("retention_hold"))) {
                handledOrgs.add(orgId);
                continue;
            }
            Object days = org.get("evidence_retention_days") != null
                    ? org.get("evidence_retention_days") : org.get("retention_days");
            if (days == null) {
                continue;
            }
            handledOrgs.add(orgId);
            total += purgeEvidence(now.minusDays(((Number) days).longValue()), orgId, List.of());
        }
        total += purgeEvidence(defaultCutoff, null, handledOrgs);
        return total;
    }

    private int purgeEvidence(LocalDateTime cutoff, String organisationId,
                              List<String> excludedOrgIds) {
        StringBuilder filter = new StringBuilder();
        List<Object> args = new ArrayList<>();
        args.add(cutoff);
        if (organisationId != null) {
            filter.append(" AND ea.workshop_id IN"
                    + " (SELECT id FROM workshops WHERE organisation_id = UNHEX(?))");
            args.add(organisationId);
        } else if (!excludedOrgIds.isEmpty()) {
            filter.append(" AND ea.workshop_id NOT IN (SELECT id FROM workshops"
                    + " WHERE organisation_id IN (");
            filter.append(String.join(",", java.util.Collections
                    .nCopies(excludedOrgIds.size(), "UNHEX(?)")));
            filter.append("))");
            args.addAll(excludedOrgIds);
        }
        String where = """
                ea.deleted_at IS NOT NULL AND ea.deleted_at < ?
                  AND ea.job_id NOT IN (SELECT id FROM inspection_jobs WHERE status = 'FINALIZED')
                """ + filter;
        Object[] params = args.toArray();
        int count = count("evidence_assets ea", where, params);
        if (count > 0 && !properties.dryRun()) {
            jdbc.update("""
                    DELETE FROM evidence_derivatives
                    WHERE evidence_asset_id IN (
                        SELECT ea.id FROM evidence_assets ea WHERE %s)
                    """.formatted(where), params);
            jdbc.update("DELETE ea FROM evidence_assets ea WHERE " + where, params);
        }
        return count;
    }

    /**
     * Security cleanup, not retention: an expired, never-used upload token is
     * useless state. Never runs in dry-run mode.
     */
    private int clearExpiredUploadTokens(LocalDateTime now) {
        if (properties.dryRun()) {
            return 0;
        }
        return jdbc.update("""
                UPDATE evidence_assets
                SET upload_token_hash = NULL, upload_token_expires_at = NULL
                WHERE upload_status = 'PENDING' AND upload_token_expires_at < ?
                """, now);
    }

    private int count(String from, String where, Object... args) {
        Integer value = jdbc.queryForObject(
                "SELECT COUNT(*) FROM " + from + " WHERE " + where, Integer.class, args);
        return value == null ? 0 : value;
    }

    private void recordSummary(Map<String, Integer> counts) {
        Map<String, Integer> summary = new LinkedHashMap<>(counts);
        audit.recordActor(null, "SYSTEM",
                properties.dryRun() ? "RETENTION_PURGE_DRY_RUN" : "RETENTION_PURGE",
                "RETENTION", null, summary, "SCHEDULED", null, null);
    }
}
