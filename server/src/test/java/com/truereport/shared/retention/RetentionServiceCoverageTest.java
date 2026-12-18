package com.truereport.shared.retention;

import com.truereport.inspections.EvidenceAsset;
import com.truereport.inspections.EvidenceAssetRepository;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.leases.WorkerLeaseService;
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
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * FULLTEST F2 (retention): RetentionService opt-in purges — disabled
 * no-op, negative-period construction guard, old delivery chain
 * (webhooks -> attempts -> requests) deletion scoped by status,
 * revoked-link pruning, expired upload-token clearing, and
 * soft-deleted evidence deletion sparing FINALIZED jobs.
 */
@SpringBootTest
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class RetentionServiceCoverageTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private EvidenceAssetRepository evidenceAssets;

    private final List<String> deliveryRequestIds = new ArrayList<>();
    private final List<UUID> assetIds = new ArrayList<>();
    private final List<String> linkIds = new ArrayList<>();
    private final List<String> versionIds = new ArrayList<>();
    private final List<UUID> legacyJobIds = new ArrayList<>();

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
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private void deleteQuietly(String sql, String param) {
        try {
            executeForeignKeysOff(sql, param);
        } catch (RuntimeException ignored) {
        }
    }

    private UUID workshopAId() {
        String hex = jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class);
        return UUID.fromString(hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-" + hex.substring(20));
    }

    private UUID insertLegacyJob(String status) {
        UUID jobId = UUID.randomUUID();
        legacyJobIds.add(jobId);
        executeForeignKeysOff("""
                INSERT INTO inspection_jobs
                    (id, workshop_id, reference, status, template_version_id, created_by,
                     customer_name, vehicle_make, vehicle_model, scope,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?, ?,
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        'FX4 Owner', 'Toyota', 'Yaris', 'FULL',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                jobId.toString(), workshopAId().toString(),
                "FX4RET" + jobId.toString().substring(0, 8).toUpperCase(), status,
                UUID.randomUUID().toString(), UUID.randomUUID().toString());
        return jobId;
    }

    private UUID insertDelivery(String status, String ageExpression) {
        String id = UUID.randomUUID().toString();
        deliveryRequestIds.add(id);
        String created = "old".equals(ageExpression)
                ? "DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 40 DAY)"
                : "UTC_TIMESTAMP(6)";
        executeForeignKeysOff(
                "INSERT INTO delivery_requests"
                        + " (id, workshop_id, job_id, report_version_id, channel, recipient_masked,"
                        + " recipient_hash, language, status, request_hash, idempotency_key_hash,"
                        + " consent_type, requested_by, pdf_attached, attempts, max_attempts,"
                        + " created_at, updated_at, version)"
                        + " VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?, ?,"
                        + " 'EMAIL', 'a***@x.test', UNHEX(?), 'en', ?,"
                        + " UNHEX(?), UNHEX(?), 'PUBLIC_LINK',"
                        + " UNHEX(REPLACE(?, '-', '')), FALSE, 1, 3, " + created
                        + ", UTC_TIMESTAMP(6), 0)",
                id, workshopAId().toString(), UUID.randomUUID().toString(),
                UUID.randomUUID().toString(), shaHex(id + ":recipient"), status,
                shaHex(id + ":request"), shaHex(id + ":idem"), UUID.randomUUID().toString());
        jdbc.update("""
                INSERT INTO delivery_attempts
                    (id, delivery_request_id, attempt_no, provider, status,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), 1, 'fake',
                        'SENT', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, UUID.randomUUID().toString(), id);
        jdbc.update("""
                INSERT INTO delivery_webhook_events
                    (id, provider, event_id, payload_hash, delivery_request_id, status,
                     received_at, created_at)
                VALUES (UNHEX(REPLACE(?, '-', '')), 'fake', ?, UNHEX(REPEAT('DD', 32)),
                        UNHEX(REPLACE(?, '-', '')), 'PROCESSED',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
                """, UUID.randomUUID().toString(), "evt-" + id, id);
        return UUID.fromString(id);
    }

    private static String shaHex(String value) {
        try {
            return java.util.HexFormat.of().formatHex(java.security.MessageDigest
                    .getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private int count(String sql, Object... params) {
        Integer value = jdbc.queryForObject(sql, Integer.class, params);
        return value == null ? 0 : value;
    }

    /** The lease is M6-05 plumbing; these tests run as the single instance. */
    private static WorkerLeaseService leases() {
        WorkerLeaseService leases = mock(WorkerLeaseService.class);
        when(leases.tryAcquire(anyString())).thenReturn(true);
        return leases;
    }

    /** Explicit day overrides only - the policy table defaults are covered elsewhere. */
    private RetentionService service(boolean enabled, int revokedLinkDays, int deliveryDays,
                                     int softDeletedEvidenceDays, boolean deleteSoftDeleted) {
        DataRetentionPolicyStore policies = mock(DataRetentionPolicyStore.class);
        when(policies.all()).thenReturn(Map.of());
        Map<String, Integer> days = Map.of(
                "public-share-links", revokedLinkDays,
                "delivery-records", deliveryDays,
                "soft-deleted-evidence", deleteSoftDeleted ? softDeletedEvidenceDays : 0);
        return new RetentionService(jdbc, leases(), policies,
                new RetentionProperties(enabled, false, null, days),
                mock(FieldAuditService.class));
    }

    @Test
    void disabledRetentionIsNoopAndNegativePeriodsRejected() {
        UUID requestId = insertDelivery("DELIVERED", "old");
        RetentionService disabled = service(false, 30, 30, 30, true);
        disabled.run();
        assertEquals(1, count("SELECT COUNT(*) FROM delivery_requests WHERE id = UNHEX(REPLACE(?, '-', ''))",
                requestId.toString()), "disabled retention deletes nothing");

        assertThrows(IllegalArgumentException.class,
                () -> new RetentionProperties(true, false, null, Map.of("delivery-records", -1)));

        RetentionService idle = service(true, 0, 0, 0, false);
        idle.run();
        assertEquals(1, count("SELECT COUNT(*) FROM delivery_requests WHERE id = UNHEX(REPLACE(?, '-', ''))",
                requestId.toString()), "zero-day periods retain everything");
    }

    @Test
    void purgesOldDeliveriesRevokedLinksTokensAndSoftDeletedEvidence() {
        UUID oldDelivery = insertDelivery("DELIVERED", "old");
        UUID freshDelivery = insertDelivery("DELIVERED", "now");
        UUID queuedDelivery = insertDelivery("QUEUED", "old");

        // Revoked link (old) via FK-off insert against a version row this
        // test inserts itself. Reading LIMIT 1 from ambient report_versions
        // made the test depend on execution order against a fresh CI DB
        // (it intermittently found none) — a FULLTEST S12 flake root-caused
        // 2026-12-14, CI run 49198384416.
        String linkId = UUID.randomUUID().toString();
        linkIds.add(linkId);
        String versionId = UUID.randomUUID().toString();
        versionIds.add(versionId);
        executeForeignKeysOff("""
                INSERT INTO report_versions
                    (id, report_id, workshop_id, version_no, report_number,
                     final_snapshot_hash, snapshot_json, snapshot_hash, finalized_at,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 1, ?, UNHEX(REPEAT('AB', 32)), '{}',
                        UNHEX(REPEAT('CD', 32)), UTC_TIMESTAMP(6),
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                versionId, UUID.randomUUID().toString(), workshopAId().toString(),
                "RPT-RET" + versionId.substring(0, 8).toUpperCase());
        executeForeignKeysOff("""
                INSERT INTO public_share_links
                    (id, workshop_id, report_version_id, status, pdf_download_enabled,
                     revoked_at, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 'REVOKED', FALSE,
                        DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 40 DAY),
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                linkId, workshopAId().toString(), versionId);

        UUID draftJob = insertLegacyJob("DRAFT");
        UUID finalizedJob = insertLegacyJob("FINALIZED");

        UUID pendingAsset = saveAsset(draftJob);
        EvidenceAsset pending = evidenceAssets.findById(pendingAsset).orElseThrow();
        pending.setUploadToken(new byte[32],
                LocalDateTime.now().minusDays(2));
        evidenceAssets.save(pending);

        UUID deletable = saveAsset(draftJob);
        EvidenceAsset deletableAsset = evidenceAssets.findById(deletable).orElseThrow();
        deletableAsset.delete(UUID.randomUUID(), LocalDateTime.now().minusDays(40));
        evidenceAssets.save(deletableAsset);

        // Finalized evidence is trigger-immutable: insert the soft-deleted
        // row directly instead of marking it through the entity.
        UUID spared = UUID.randomUUID();
        assetIds.add(spared);
        executeForeignKeysOff("""
                INSERT INTO evidence_assets
                    (id, workshop_id, job_id, inspection_item_id, storage_key, content_hash,
                     mime, bytes, captured_at, uploaded_by, upload_status,
                     deleted_at, deleted_by, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        'fx4-retention/spared', UNHEX(REPEAT('AB', 32)),
                        'image/jpeg', 10, UTC_TIMESTAMP(6), UNHEX(REPLACE(?, '-', '')), 'VERIFIED',
                        DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 40 DAY),
                        UNHEX(REPLACE(?, '-', '')), UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                spared.toString(), workshopAId().toString(), finalizedJob.toString(),
                UUID.randomUUID().toString(), UUID.randomUUID().toString(),
                UUID.randomUUID().toString());

        RetentionService retention = service(true, 30, 30, 30, true);
        retention.run();

        assertEquals(0, count("SELECT COUNT(*) FROM delivery_requests WHERE id = UNHEX(REPLACE(?, '-', ''))",
                oldDelivery.toString()), "old delivered request purged");
        assertEquals(0, count("SELECT COUNT(*) FROM delivery_attempts WHERE delivery_request_id = UNHEX(REPLACE(?, '-', ''))",
                oldDelivery.toString()), "attempts purged with the request");
        assertEquals(0, count("SELECT COUNT(*) FROM delivery_webhook_events WHERE delivery_request_id = UNHEX(REPLACE(?, '-', ''))",
                oldDelivery.toString()), "webhook events purged with the request");
        assertEquals(1, count("SELECT COUNT(*) FROM delivery_requests WHERE id = UNHEX(REPLACE(?, '-', ''))",
                freshDelivery.toString()), "fresh delivery retained");
        assertEquals(1, count("SELECT COUNT(*) FROM delivery_requests WHERE id = UNHEX(REPLACE(?, '-', ''))",
                queuedDelivery.toString()), "non-terminal deliveries retained");

        assertEquals(0, count("SELECT COUNT(*) FROM public_share_links WHERE id = UNHEX(REPLACE(?, '-', ''))",
                linkId), "old revoked link purged");

        EvidenceAsset cleared = evidenceAssets.findById(pendingAsset).orElseThrow();
        assertNull(cleared.getUploadTokenHash(), "expired upload token cleared");
        assertNull(cleared.getUploadTokenExpiresAt());

        assertTrue(evidenceAssets.findById(deletable).isEmpty(),
                "old soft-deleted evidence on a draft job purged");
        assertTrue(evidenceAssets.findById(spared).isPresent(),
                "soft-deleted evidence on a FINALIZED job is never purged");
        assertNotNull(evidenceAssets.findById(spared).orElseThrow().getDeletedAt());
    }

    private UUID saveAsset(UUID jobId) {
        EvidenceAsset asset = new EvidenceAsset(UUID.randomUUID(), workshopAId(), jobId,
                UUID.randomUUID(), null, "fx4-retention/" + UUID.randomUUID(),
                "x".repeat(32).getBytes(StandardCharsets.UTF_8), "image/jpeg", 10,
                LocalDateTime.now(), UUID.randomUUID());
        EvidenceAsset saved = evidenceAssets.save(asset);
        assetIds.add(saved.getId());
        return saved.getId();
    }

    @AfterEach
    void cleanup() {
        for (String id : deliveryRequestIds) {
            deleteQuietly("DELETE FROM delivery_webhook_events WHERE delivery_request_id = UNHEX(REPLACE(?, '-', ''))", id);
            deleteQuietly("DELETE FROM delivery_attempts WHERE delivery_request_id = UNHEX(REPLACE(?, '-', ''))", id);
            deleteQuietly("DELETE FROM delivery_requests WHERE id = UNHEX(REPLACE(?, '-', ''))", id);
        }
        for (String id : linkIds) {
            deleteQuietly("DELETE FROM public_share_links WHERE id = UNHEX(REPLACE(?, '-', ''))", id);
        }
        for (String id : versionIds) {
            deleteQuietly("DELETE FROM report_versions WHERE id = UNHEX(REPLACE(?, '-', ''))", id);
        }
        for (UUID id : assetIds) {
            deleteQuietly("DELETE FROM evidence_derivatives WHERE evidence_asset_id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            deleteQuietly("DELETE FROM evidence_assets WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
        }
        for (UUID id : legacyJobIds) {
            deleteQuietly("DELETE FROM inspection_jobs WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
        }
    }
}
