package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.inspections.ConsentRecord;
import com.truereport.inspections.ConsentRecordRepository;
import com.truereport.inspections.InspectionFinalSnapshot;
import com.truereport.inspections.InspectionFinalSnapshotRepository;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.reports.PublicReportService.Resolution;
import com.truereport.reports.PublicReportService.Status;
import com.truereport.reports.api.ReportAdminDto;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import javax.sql.DataSource;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;

/**
 * M2-03 hybrid parity: with BOTH the legacy and the clean model present for the
 * same job, the admin report path and the public link must serve the same clean
 * snapshot (clean-first dispatch). A legacy-only fixture must still be served
 * by the frozen legacy path.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class HybridParityTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PlatformJobStore platformJobs;
    @Autowired
    private PlatformJobTokenService platformTokens;
    @Autowired
    private ReportTokenService reportTokens;
    @Autowired
    private ReportService reportService;
    @Autowired
    private LegacyReportService legacyReportService;
    @Autowired
    private PublicReportService publicReports;
    @Autowired
    private PublicShareLinkRepository links;
    @Autowired
    private ReportGenerationService generationService;
    @Autowired
    private InspectionFinalSnapshotRepository finalSnapshots;
    @Autowired
    private ConsentRecordRepository consents;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private ObjectStorage storage;

    private final List<UUID> legacyJobIds = new ArrayList<>();
    private final List<String> platformJobIds = new ArrayList<>();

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

    private static String dashed(String hex) {
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-" + hex.substring(20);
    }

    private UUID workshopAId() {
        return UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class)));
    }

    private UUID userId(String email) {
        return UUID.fromString(dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM users WHERE email = ?", String.class, email)));
    }

    private CurrentUser workshopAdmin() {
        return new CurrentUser(userId("admin.a@truereport.test"), "admin.a@truereport.test",
                "WORKSHOP_ADMIN", workshopAId(), UUID.randomUUID());
    }

    private static byte[] sha256(String text) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(text.getBytes(StandardCharsets.UTF_8));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String legacySnapshotJson(String reference) {
        return """
                {"reference":"%s","language":"en","finalizedAt":"2026-12-13T10:00:00Z",
                 "vehicleMake":"Toyota","vehicleModel":"Yaris","vehicleYear":2022,
                 "vehicleVin":"9BWZZZ377VT123456","odometerValue":100,"odometerUnit":"KM",
                 "vehicleType":"SEDAN","transmission":"AUTOMATIC","fuelType":"PETROL",
                 "scope":"FULL","templateVersionNo":1,"workshopName":"Workshop A",
                 "technicianName":"Tech A",
                 "items":[{"item":{"stableCode":"ITM-01","labelEn":"Brake pedal",
                                    "categoryLabelEn":"Brakes","safetyCritical":false},
                            "assessment":{"resultCode":"NO_ISSUE_OBSERVED"},"evidence":[]}]}
                """.formatted(reference);
    }

    private UUID insertLegacyJob(String reference) {
        UUID jobId = UUID.randomUUID();
        legacyJobIds.add(jobId);
        executeForeignKeysOff("""
                INSERT INTO inspection_jobs
                    (id, workshop_id, reference, status, template_version_id,
                     assigned_technician_id, created_by, customer_name,
                     vehicle_make, vehicle_model, scope, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?, 'FINALIZED',
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 'Hybrid Owner', 'Toyota', 'Yaris', 'FULL',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                jobId.toString(), workshopAId().toString(), reference,
                UUID.randomUUID().toString(), userId("tech.a@truereport.test").toString(),
                userId("admin.a@truereport.test").toString());
        String json = legacySnapshotJson(reference);
        finalSnapshots.save(new InspectionFinalSnapshot(workshopAId(), jobId, json, sha256(json)));
        consents.save(new ConsentRecord(workshopAId(), jobId, "PUBLIC_LINK", "GRANTED", "v1",
                sha256("wording"), userId("admin.a@truereport.test"), "IN_APP", "m2-03-parity"));
        return jobId;
    }

    private UUID legacyVersionId(UUID jobId) {
        String hex = jdbc.queryForObject("""
                SELECT HEX(v.id) FROM report_versions v
                JOIN reports r ON r.id = v.report_id WHERE r.job_id = UNHEX(REPLACE(?, '-', ''))
                """, String.class, jobId.toString());
        return UUID.fromString(dashed(hex));
    }

    /** Creates the legacy report model lazily, then makes its link ACTIVE + READY. */
    private ReportAdminDto prepareLegacyModel(CurrentUser admin, UUID jobId, String token) {
        ReportAdminDto dto = legacyReportService.adminForJob(admin, jobId);
        generationService.poll();
        PublicShareLink link = links
                .findFirstByReportVersionIdOrderByCreatedAtDesc(legacyVersionId(jobId))
                .orElseThrow();
        link.activate(reportTokens.hash(token), LocalDateTime.now());
        links.save(link);
        return dto;
    }

    private String platformSnapshotJson() throws Exception {
        ReportSnapshot.ItemSnapshot item = new ReportSnapshot.ItemSnapshot(
                "ITM-01", "Brake pedal", "", "Press pedal", "", "Brake pedal", "Press pedal",
                "Min 10mm", "NO_ISSUE_OBSERVED", "", "", "", "", "",
                List.of(), List.of(), null, "");
        ReportSnapshot snapshot = new ReportSnapshot(
                "RPT-CLEAN-" + RUN, 1, "2026-12-13T10:00:00Z", "2026-12-13T10:00:00Z",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "****3456", 100, "KM",
                        "SEDAN", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 1, "2026-12-13T10:00:00Z"),
                new ReportSnapshot.Workshop("Workshop A", "Main"),
                new ReportSnapshot.Technician("Tech A"),
                null,
                new ReportSnapshot.Coverage(1, 1, 1, 0, 0, 0),
                new ReportSnapshot.Summary(0, 0, 1, 100.0),
                100, "A", false, null,
                List.of(),
                List.of(new ReportSnapshot.Category("Brakes", "", "Brakes", List.of(item))),
                List.of(),
                List.of("limitation"), "disclaimer", "hash", "en");
        return objectMapper.writeValueAsString(snapshot);
    }

    private void insertPlatformModel(UUID jobId, String token) throws Exception {
        String jobKey = jobId.toString();
        platformJobIds.add(jobKey);
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_email,
                 customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                 vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                 consent_granted, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                jobKey,
                workshopAId().toString(),
                "M203" + RUN,
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Clean Owner"),
                pii.encrypt("clean@truereport.test"),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        String snapshotJson = platformSnapshotJson();
        String versionId = platformJobs.insertReportVersion(
                jobKey, 1, snapshotJson, platformTokens.hash(snapshotJson),
                UUID.randomUUID().toString());
        platformJobs.insertLink(jobKey, versionId, platformTokens.hash(token),
                platformTokens.encrypt(token), false);
    }

    @Test
    void adminAndPublicServeTheSameCleanSnapshotWhenBothModelsExist() throws Exception {
        CurrentUser admin = workshopAdmin();
        String sharedToken = "m203-shared-" + RUN;
        UUID jobId = insertLegacyJob("RPT-LEGACY-" + RUN);

        ReportAdminDto legacyDto = prepareLegacyModel(admin, jobId, sharedToken);
        assertEquals("RPT-LEGACY-" + RUN, legacyDto.reportNumber(),
                "legacy model must be servable for the fixture to prove ordering");

        insertPlatformModel(jobId, sharedToken);

        ReportAdminDto adminDto = reportService.adminForJob(admin, jobId);
        assertEquals("RPT-CLEAN-" + RUN, adminDto.content().reportNumber(),
                "admin path must be clean-first when both models exist");
        assertEquals(jobId, adminDto.jobId());

        Resolution publicResolution = publicReports.resolve(sharedToken, "en");
        assertEquals(Status.ACTIVE, publicResolution.status());
        assertEquals("RPT-CLEAN-" + RUN, publicResolution.resolved().page().get("reportNumber"),
                "public link must be clean-first when both models exist");
        assertEquals(adminDto.content().reportNumber(),
                publicResolution.resolved().page().get("reportNumber"),
                "admin and public paths serve the identical clean snapshot");
        assertNotEquals(legacyDto.reportNumber(), adminDto.content().reportNumber());
    }

    @Test
    void legacyOnlyFixtureStillServedByFrozenLegacyPath() {
        CurrentUser admin = workshopAdmin();
        String legacyToken = "m203-legacy-" + RUN;
        UUID jobId = insertLegacyJob("RPT-ONLY-" + RUN);

        ReportAdminDto legacyDto = prepareLegacyModel(admin, jobId, legacyToken);
        ReportAdminDto served = reportService.adminForJob(admin, jobId);
        assertEquals(legacyDto.reportNumber(), served.reportNumber(),
                "no platform job -> frozen legacy admin path");

        Resolution resolution = publicReports.resolve(legacyToken, "en");
        assertEquals(Status.ACTIVE, resolution.status());
        assertEquals("RPT-ONLY-" + RUN, resolution.resolved().page().get("reportNumber"),
                "no clean link -> frozen legacy public path");
        assertNotNull(resolution.resolved().report());
    }

    @AfterEach
    void cleanup() {
        for (String jobId : platformJobIds) {
            for (String sql : List.of(
                    "DELETE FROM platform_report_documents WHERE report_version_id IN "
                            + "(SELECT id FROM platform_report_versions WHERE job_id = ?)",
                    "DELETE FROM platform_public_links WHERE job_id = ?",
                    "DELETE FROM platform_report_versions WHERE job_id = ?",
                    "DELETE FROM platform_jobs WHERE id = ?")) {
                try {
                    executeForeignKeysOff(sql, jobId);
                } catch (RuntimeException ignored) {
                }
            }
        }
        for (UUID jobId : legacyJobIds) {
            String key = jobId.toString();
            try {
                List<String> keys = jdbc.queryForList("""
                        SELECT a.storage_key FROM report_artifacts a
                        JOIN report_versions v ON v.id = a.report_version_id
                        JOIN reports r ON r.id = v.report_id
                        WHERE r.job_id = UNHEX(REPLACE(?, '-', ''))
                        """, String.class, key);
                for (String storageKey : keys) {
                    try {
                        storage.delete(storageKey);
                    } catch (RuntimeException ignored) {
                    }
                }
            } catch (RuntimeException ignored) {
            }
            String[] statements = {
                    "DELETE FROM report_artifacts WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM evidence_derivatives WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM public_share_links WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM report_generation_jobs WHERE report_version_id IN "
                            + "(SELECT v.id FROM report_versions v JOIN reports r ON r.id = v.report_id "
                            + "WHERE r.job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM report_versions WHERE report_id IN "
                            + "(SELECT id FROM reports WHERE job_id = UNHEX(REPLACE(?, '-', '')))",
                    "DELETE FROM reports WHERE job_id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM inspection_final_snapshots WHERE job_id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM consent_records WHERE job_id = UNHEX(REPLACE(?, '-', ''))",
                    "DELETE FROM inspection_jobs WHERE id = UNHEX(REPLACE(?, '-', ''))",
            };
            for (String sql : statements) {
                try {
                    executeForeignKeysOff(sql, key);
                } catch (RuntimeException ignored) {
                }
            }
        }
    }
}
