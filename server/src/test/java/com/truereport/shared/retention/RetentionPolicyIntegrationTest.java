package com.truereport.shared.retention;

import com.truereport.inspections.EvidenceAsset;
import com.truereport.inspections.EvidenceAssetRepository;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import javax.sql.DataSource;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * M6-09 retention against the real schema (V187): the policy table supplies
 * the defaults, each class keeps rows inside the window and removes old
 * terminal rows, dry-run counts without deleting, audit events are never
 * purged, the worker lease is honoured once, and an organisation's legal hold
 * / evidence retention override controls evidence deletion.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class RetentionPolicyIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private DataRetentionPolicyStore policyStore;
    @Autowired
    private FieldAuditService audit;
    @Autowired
    private EvidenceAssetRepository evidenceAssets;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private WorkshopRepository workshops;

    private final List<String> webhookDeliveryIds = new ArrayList<>();
    private final List<String> conflictIds = new ArrayList<>();
    private final List<String> bucketKeys = new ArrayList<>();
    private final List<UUID> orgIds = new ArrayList<>();
    private final List<UUID> workshopIds = new ArrayList<>();
    private final List<UUID> jobIds = new ArrayList<>();
    private final List<UUID> assetIds = new ArrayList<>();

    // ---------------------------------------------------------------- fixtures

    private RetentionService service(boolean enabled, boolean dryRun, Map<String, Integer> days) {
        WorkerLeaseService leases = mock(WorkerLeaseService.class);
        when(leases.tryAcquire(anyString())).thenReturn(true);
        return new RetentionService(jdbc, leases, policyStore,
                new RetentionProperties(enabled, dryRun, null, days), audit);
    }

    /** Every policy class pinned to 0 except the ones under test (isolation). */
    private Map<String, Integer> isolated(Map<String, Integer> active) {
        Map<String, Integer> days = new HashMap<>();
        policyStore.all().keySet().forEach(dataClass -> days.put(dataClass, 0));
        days.putAll(active);
        return days;
    }

    private void executeForeignKeysOff(String sql, Object... params) {
        try (Connection connection = dataSource.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            try (var toggle = connection.createStatement()) {
                toggle.execute("SET FOREIGN_KEY_CHECKS=0");
            }
            try {
                for (int i = 0; i < params.length; i++) {
                    statement.setObject(i + 1, params[i]);
                }
                statement.executeUpdate();
            } finally {
                try (var toggle = connection.createStatement()) {
                    toggle.execute("SET FOREIGN_KEY_CHECKS=1");
                }
            }
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private void deleteQuietly(String sql, String param) {
        try {
            executeForeignKeysOff(sql, param);
        } catch (RuntimeException ignored) {
        }
    }

    private String insertWebhookDelivery(String status, String ageExpression) {
        String id = UUID.randomUUID().toString();
        webhookDeliveryIds.add(id);
        String created = "old".equals(ageExpression)
                ? "DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 40 DAY)" : "UTC_TIMESTAMP(6)";
        executeForeignKeysOff("""
                INSERT INTO webhook_deliveries
                    (id, subscription_id, event_id, event_type, payload_json, status,
                     attempts, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        ?, 'job.published', '{}', ?, 1, %s, UTC_TIMESTAMP(6), 0)
                """.formatted(created), id, UUID.randomUUID().toString(), "evt-" + id, status);
        return id;
    }

    private String insertSyncConflict(String state, String resolvedExpression) {
        String id = UUID.randomUUID().toString();
        conflictIds.add(id);
        executeForeignKeysOff("""
                INSERT INTO platform_sync_conflicts
                    (id, job_id, item_code, state, created_at, resolved_at)
                VALUES (?, ?, 'ITEM-1', ?, DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 40 DAY), %s)
                """.formatted(resolvedExpression), id, UUID.randomUUID().toString(), state);
        return id;
    }

    private void insertExpiredBucket() {
        String key = "retention-test:" + UUID.randomUUID();
        bucketKeys.add(key);
        jdbc.update("""
                INSERT INTO rate_limit_buckets (bucket_key, window_start, counter, expires_at)
                VALUES (?, DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 2 HOUR), 1,
                        DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 1 HOUR))
                """, key);
    }

    private int count(String sql, Object... params) {
        Integer value = jdbc.queryForObject(sql, Integer.class, params);
        return value == null ? 0 : value;
    }

    // ------------------------------------------------------------------- tests

    @Test
    void policyTableDocumentsEveryClassAndNeverAllowsPurgingAuditEvents() {
        Map<String, DataRetentionPolicyStore.PolicyRow> policy = policyStore.all();
        assertTrue(policy.containsKey(RetentionService.PUBLIC_SHARE_LINKS));
        assertTrue(policy.containsKey(RetentionService.SOFT_DELETED_EVIDENCE));
        DataRetentionPolicyStore.PolicyRow auditRow = policy.get(RetentionService.AUDIT_EVENTS);
        assertFalse(auditRow.purgeable(), "audit events are archived, never deleted");
        assertEquals(null, auditRow.retentionDays());
    }

    @Test
    void purgesOnlyRowsOutsideTheWindowPerClass() {
        String oldDelivery = insertWebhookDelivery("SENT", "old");
        String freshDelivery = insertWebhookDelivery("SENT", "now");
        String pendingDelivery = insertWebhookDelivery("PENDING", "old");
        String oldResolved = insertSyncConflict("RESOLVED",
                "DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 40 DAY)");
        String openConflict = insertSyncConflict("OPEN", "NULL");
        insertExpiredBucket();
        String bucket = bucketKeys.get(bucketKeys.size() - 1);

        Map<String, Integer> counts = service(true, false, isolated(Map.of(
                "webhook-deliveries", 30, "sync-conflicts", 30, "rate-limit-buckets", 1)))
                .runOnce();

        assertEquals(0, count("SELECT COUNT(*) FROM webhook_deliveries WHERE id = UNHEX(REPLACE(?, '-', ''))",
                oldDelivery), "old terminal delivery purged");
        assertEquals(1, count("SELECT COUNT(*) FROM webhook_deliveries WHERE id = UNHEX(REPLACE(?, '-', ''))",
                freshDelivery), "fresh delivery retained");
        assertEquals(1, count("SELECT COUNT(*) FROM webhook_deliveries WHERE id = UNHEX(REPLACE(?, '-', ''))",
                pendingDelivery), "pending delivery retained");
        assertEquals(0, count("SELECT COUNT(*) FROM platform_sync_conflicts WHERE id = ?", oldResolved),
                "old resolved conflict purged");
        assertEquals(1, count("SELECT COUNT(*) FROM platform_sync_conflicts WHERE id = ?", openConflict),
                "open conflict retained");
        assertEquals(0, count("SELECT COUNT(*) FROM rate_limit_buckets WHERE bucket_key = ?", bucket),
                "expired bucket purged");
        assertTrue(counts.get("webhook-deliveries") >= 1);
    }

    @Test
    void dryRunCountsWithoutDeletingAnything() {
        String oldDelivery = insertWebhookDelivery("SENT", "old");
        Map<String, Integer> counts = service(true, true,
                isolated(Map.of("webhook-deliveries", 30))).runOnce();
        assertTrue(counts.get("webhook-deliveries") >= 1, "dry run reports the match");
        assertEquals(1, count("SELECT COUNT(*) FROM webhook_deliveries WHERE id = UNHEX(REPLACE(?, '-', ''))",
                oldDelivery), "dry run deletes nothing");
    }

    @Test
    void auditEventsAreNeverPurgedEvenWhenAWindowIsConfigured() {
        String probe = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_audit_events
                    (id, action_code, entity_type, occurred_at, pii_protected)
                VALUES (?, ?, 'RETENTION_TEST', DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 400 DAY), TRUE)
                """, probe, "RETENTION_PROBE_" + RUN);
        service(true, false, isolated(Map.of("audit-events", 1))).runOnce();
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events WHERE id = ?", probe),
                "audit evidence is retained regardless of the window");
    }

    @Test
    void aHeldOrLongerRetentionOrganisationControlsEvidenceDeletion() {
        Organisation held = organisations.save(
                new Organisation("Held org " + RUN, "held-" + RUN));
        orgIds.add(held.getId());
        jdbc.update("UPDATE organisations SET retention_hold = TRUE WHERE id = UNHEX(?)",
                held.getId().toString().replace("-", ""));
        UUID heldWorkshop = workshop(held);
        UUID heldAsset = oldSoftDeletedAsset(heldWorkshop);

        Organisation shortRetention = organisations.save(
                new Organisation("Short org " + RUN, "short-" + RUN));
        orgIds.add(shortRetention.getId());
        jdbc.update("""
                UPDATE organisations SET evidence_retention_days = 1
                WHERE id = UNHEX(?)
                """, shortRetention.getId().toString().replace("-", ""));
        UUID shortWorkshop = workshop(shortRetention);
        UUID shortAsset = oldSoftDeletedAsset(shortWorkshop);

        service(true, false, isolated(Map.of("soft-deleted-evidence", 365))).runOnce();

        assertTrue(evidenceAssets.findById(heldAsset).isPresent(),
                "legal hold blocks evidence deletion");
        assertTrue(evidenceAssets.findById(shortAsset).isEmpty(),
                "per-org evidence retention (1 day) wins over the 365-day class default");
    }

    @Test
    void leaseHeldElsewhereSkipsTheWholePass() {
        WorkerLeaseService leases = mock(WorkerLeaseService.class);
        when(leases.tryAcquire(anyString())).thenReturn(false);
        JdbcTemplate jdbcMock = mock(JdbcTemplate.class);
        RetentionService retention = new RetentionService(jdbcMock, leases, policyStore,
                new RetentionProperties(true, false, null, Map.of()), audit);
        retention.run();
        verifyNoInteractions(jdbcMock);
    }

    // ---------------------------------------------------------------- helpers

    private UUID workshop(Organisation organisation) {
        Workshop workshop = new Workshop("Retention branch " + UUID.randomUUID());
        workshop.setOrganisationId(organisation.getId());
        Workshop saved = workshops.save(workshop);
        workshopIds.add(saved.getId());
        return saved.getId();
    }

    private UUID oldSoftDeletedAsset(UUID workshopId) {
        UUID jobId = insertLegacyJob(workshopId);
        EvidenceAsset asset = new EvidenceAsset(UUID.randomUUID(), workshopId, jobId,
                UUID.randomUUID(), null, "fx4-retention/" + UUID.randomUUID(),
                "x".repeat(32).getBytes(StandardCharsets.UTF_8), "image/jpeg", 10,
                LocalDateTime.now(), UUID.randomUUID());
        asset.delete(UUID.randomUUID(), LocalDateTime.now().minusDays(40));
        UUID id = evidenceAssets.save(asset).getId();
        assetIds.add(id);
        return id;
    }

    private UUID insertLegacyJob(UUID workshopId) {
        UUID jobId = UUID.randomUUID();
        jobIds.add(jobId);
        executeForeignKeysOff("""
                INSERT INTO inspection_jobs
                    (id, workshop_id, reference, status, template_version_id, created_by,
                     customer_name, vehicle_make, vehicle_model, scope,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?, 'DRAFT',
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        'Retention Owner', 'Toyota', 'Yaris', 'FULL',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, jobId.toString(), workshopId.toString(),
                "RET" + jobId.toString().substring(0, 8).toUpperCase(),
                UUID.randomUUID().toString(), UUID.randomUUID().toString());
        return jobId;
    }

    @AfterEach
    void cleanup() {
        for (String id : webhookDeliveryIds) {
            deleteQuietly("DELETE FROM webhook_deliveries WHERE id = UNHEX(REPLACE(?, '-', ''))", id);
        }
        for (String id : conflictIds) {
            deleteQuietly("DELETE FROM platform_sync_conflicts WHERE id = ?", id);
        }
        for (String key : bucketKeys) {
            jdbc.update("DELETE FROM rate_limit_buckets WHERE bucket_key = ?", key);
        }
        for (UUID id : assetIds) {
            deleteQuietly("DELETE FROM evidence_derivatives WHERE evidence_asset_id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
            deleteQuietly("DELETE FROM evidence_assets WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
        }
        for (UUID id : jobIds) {
            deleteQuietly("DELETE FROM inspection_jobs WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
        }
        for (UUID id : workshopIds) {
            deleteQuietly("DELETE FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
        }
        for (UUID id : orgIds) {
            deleteQuietly("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
        }
    }
}
