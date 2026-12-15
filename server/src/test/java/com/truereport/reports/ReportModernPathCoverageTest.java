package com.truereport.reports;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.inspections.ConsentRecord;
import com.truereport.inspections.ConsentRecordRepository;
import com.truereport.inspections.InspectionFinalSnapshot;
import com.truereport.inspections.InspectionFinalSnapshotRepository;
import com.truereport.reports.api.ReportStatusDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import javax.sql.DataSource;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (reports): ReportService modern (JPA) path — a FINALIZED
 * legacy inspection job with a final snapshot lazily becomes
 * report+version+generation job+pending link on first admin read; then
 * retry/poll to READY, admin PDF download, link activation state,
 * revocation reasons, pdf-download toggle, missing-snapshot/not-finalized
 * guards, and technicianStatus assignment rules.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ReportModernPathCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private InspectionFinalSnapshotRepository finalSnapshots;
    @Autowired
    private ConsentRecordRepository consents;
    @Autowired
    private PublicShareLinkRepository links;
    @Autowired
    private ReportGenerationService generationService;
    @Autowired
    private ReportService reportService;
    @Autowired
    private com.truereport.shared.storage.ObjectStorage storage;

    @LocalServerPort
    private int port;

    private final List<UUID> jobIds = new ArrayList<>();

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode read(String body) {
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        var spec = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return spec.retrieve().toEntity(String.class);
    }

    private JsonNode json(String method, String path, String token, Object body) {
        return read(raw(method, path, token, body).getBody());
    }

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .get("accessToken").asText();
    }

    private void expectFail(String code, int status, Runnable action) {
        try {
            action.run();
            fail("expected " + status + " " + code);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(code), e.getResponseBodyAsString());
        }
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

    private static byte[] sha256(String text) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(text.getBytes(StandardCharsets.UTF_8));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String finalSnapshotJson() {
        return """
                {"reference":"RPT-FX4M-%s","language":"en","finalizedAt":"2026-12-13T10:00:00Z",
                 "vehicleMake":"Toyota","vehicleModel":"Yaris","vehicleYear":2022,
                 "vehicleVin":"9BWZZZ377VT123456","odometerValue":100,"odometerUnit":"KM",
                 "vehicleType":"SEDAN","transmission":"AUTOMATIC","fuelType":"PETROL",
                 "scope":"FULL","templateVersionNo":1,"workshopName":"Workshop A",
                 "technicianName":"Tech A",
                 "items":[{"item":{"stableCode":"ITM-01","labelEn":"Brake pedal",
                                   "categoryLabelEn":"Brakes","safetyCritical":false},
                           "assessment":{"resultCode":"NO_ISSUE_OBSERVED"},"evidence":[]}]}
                """.formatted(RUN);
    }

    private UUID insertLegacyJob(String status, UUID assignedTechnicianId, UUID createdBy) {
        UUID jobId = UUID.randomUUID();
        jobIds.add(jobId);
        executeForeignKeysOff("""
                INSERT INTO inspection_jobs
                    (id, workshop_id, reference, status, template_version_id,
                     assigned_technician_id, created_by, customer_name,
                     vehicle_make, vehicle_model, scope, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?, ?,
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 'FX4 Owner', 'Toyota', 'Yaris', 'FULL',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                jobId.toString(), workshopAId().toString(), "FX4M" + RUN + jobId.toString().substring(0, 6).toUpperCase(),
                status, UUID.randomUUID().toString(),
                assignedTechnicianId == null ? UUID.randomUUID().toString() : assignedTechnicianId.toString(),
                createdBy.toString());
        return jobId;
    }

    private void insertSnapshot(UUID jobId) {
        String json = finalSnapshotJson();
        finalSnapshots.save(new InspectionFinalSnapshot(
                workshopAId(), jobId, json, sha256(json)));
    }

    private void insertConsent(UUID jobId, String status) {
        consents.save(new ConsentRecord(workshopAId(), jobId, "PUBLIC_LINK", status, "v1",
                sha256("wording"), userId("admin.a@truereport.test"), "IN_APP", "fx4-ref"));
    }

    private UUID makeFinalizedJob(boolean withConsent) {
        UUID jobId = insertLegacyJob("FINALIZED",
                userId("tech.a@truereport.test"), userId("admin.a@truereport.test"));
        insertSnapshot(jobId);
        if (withConsent) {
            insertConsent(jobId, "GRANTED");
        }
        return jobId;
    }

    private String path(UUID jobId) {
        return "/api/v1/workshop/jobs/" + jobId + "/report";
    }

    private UUID versionIdFor(UUID jobId) {
        String hex = jdbc.queryForObject("""
                SELECT HEX(v.id) FROM report_versions v
                JOIN reports r ON r.id = v.report_id WHERE r.job_id = UNHEX(REPLACE(?, '-', ''))
                """, String.class, jobId.toString());
        return UUID.fromString(dashed(hex));
    }

    private void updateGenerationStatus(UUID jobId, String status) {
        executeForeignKeysOff("""
                UPDATE report_generation_jobs SET status = ?
                WHERE report_version_id = UNHEX(REPLACE(?, '-', ''))
                """, status, versionIdFor(jobId).toString());
    }

    @Test
    void modernAdminLifecycleFromLazyCreationToRevokedLink() {
        String wsA = tokenOf("admin.a@truereport.test");
        UUID jobId = makeFinalizedJob(true);

        JsonNode admin = json("GET", path(jobId), wsA, null);
        assertEquals("QUEUED", admin.path("generationStatus").asText(), admin.toString());
        assertEquals("PENDING_CONSENT", admin.path("linkState").asText());
        assertEquals("GRANTED", admin.path("consentState").asText());
        assertEquals("RPT-FX4M-" + RUN, admin.path("reportNumber").asText());
        assertEquals(false, admin.path("pdfReady").asBoolean());
        assertEquals(0, admin.path("attempts").asInt());

        expectFail("REPORT_NOT_READY", 409, () -> raw("GET", path(jobId) + "/pdf", wsA, null));

        JsonNode retried = json("POST", path(jobId) + "/retry", wsA, null);
        assertEquals("QUEUED", retried.path("generationStatus").asText());

        generationService.poll();

        JsonNode ready = json("GET", path(jobId), wsA, null);
        assertEquals("READY", ready.path("generationStatus").asText(), ready.toString());
        assertEquals(true, ready.path("reportReady").asBoolean());
        assertEquals(true, ready.path("pdfReady").asBoolean());
        assertEquals(1, ready.path("attempts").asInt());

        ResponseEntity<byte[]> pdf = client().get().uri(path(jobId) + "/pdf")
                .header("Authorization", "Bearer " + wsA).retrieve().toEntity(byte[].class);
        assertEquals(200, pdf.getStatusCode().value());
        assertTrue(pdf.getBody() != null && pdf.getBody().length > 4 && pdf.getBody()[0] == '%',
                "modern admin PDF bytes");

        // Retry on a READY job is a no-op read.
        JsonNode retryReady = json("POST", path(jobId) + "/retry", wsA, null);
        assertEquals("READY", retryReady.path("generationStatus").asText());
        assertEquals(1, retryReady.path("attempts").asInt());

        JsonNode toggled = json("PUT", path(jobId) + "/pdf-download", wsA, Map.of("enabled", true));
        assertEquals(true, toggled.path("pdfDownloadEnabled").asBoolean(), toggled.toString());

        // Legacy links cannot be newly activated over HTTP; an ACTIVE link reads back.
        expectFail("LEGACY_JOB_READ_ONLY", 410, () -> raw("POST", path(jobId) + "/link", wsA, null));
        PublicShareLink link = links.findFirstByReportVersionIdOrderByCreatedAtDesc(versionIdFor(jobId))
                .orElseThrow();
        link.activate(sha256("token"), LocalDateTime.now());
        links.save(link);
        JsonNode active = json("POST", path(jobId) + "/link", wsA, null);
        assertEquals("ACTIVE", active.path("state").asText());
        assertEquals(1, json("GET", path(jobId), wsA, null).path("activeLinkCount").asInt());

        expectFail("REVOCATION_REASON_INVALID", 422, () -> raw("POST", path(jobId) + "/link/revoke",
                wsA, Map.of("reasonCode", "BOGUS")));
        JsonNode revoked = json("POST", path(jobId) + "/link/revoke", wsA,
                Map.of("reasonCode", "PRIVACY", "note", "fx4 modern path"));
        assertEquals("REVOKED", revoked.path("state").asText(), revoked.toString());
        JsonNode revokedAgain = json("POST", path(jobId) + "/link/revoke", wsA,
                Map.of("reasonCode", "PRIVACY"));
        assertEquals("REVOKED", revokedAgain.path("state").asText());
    }

    @Test
    void modernGuardsNotFinalizedMissingSnapshotGeneratingAndNoLink() {
        String wsA = tokenOf("admin.a@truereport.test");

        UUID draftJob = insertLegacyJob("DRAFT",
                userId("tech.a@truereport.test"), userId("admin.a@truereport.test"));
        expectFail("REPORT_NOT_READY", 409, () -> raw("GET", path(draftJob), wsA, null));

        UUID noSnapshot = insertLegacyJob("FINALIZED",
                userId("tech.a@truereport.test"), userId("admin.a@truereport.test"));
        expectFail("REPORT_NOT_READY", 409, () -> raw("GET", path(noSnapshot), wsA, null));

        expectFail("NOT_FOUND", 404, () -> raw("GET", path(UUID.randomUUID()), wsA, null));

        String plat = tokenOf("platform@truereport.test");
        UUID jobId = makeFinalizedJob(false);
        expectFail("FORBIDDEN", 403, () -> raw("GET", path(jobId), plat, null));

        json("GET", path(jobId), wsA, null); // lazily creates report+version+job+link
        updateGenerationStatus(jobId, "GENERATING");
        expectFail("REPORT_GENERATING", 409, () -> raw("POST", path(jobId) + "/retry", wsA, null));
        updateGenerationStatus(jobId, "QUEUED");

        executeForeignKeysOff(
                "DELETE FROM public_share_links WHERE report_version_id = UNHEX(REPLACE(?, '-', ''))",
                versionIdFor(jobId).toString());
        expectFail("LINK_NOT_CREATED", 409, () -> raw("PUT", path(jobId) + "/pdf-download",
                wsA, Map.of("enabled", true)));
        expectFail("LINK_NOT_CREATED", 409, () -> raw("POST", path(jobId) + "/link/revoke",
                wsA, Map.of("reasonCode", "PRIVACY")));
    }

    @Test
    void technicianStatusAssignmentRules() {
        String wsA = tokenOf("admin.a@truereport.test");
        UUID techA = userId("tech.a@truereport.test");

        UUID jobId = makeFinalizedJob(false);
        JsonNode admin = json("GET", path(jobId), wsA, null);
        assertEquals("MISSING_OR_NOT_GRANTED", admin.path("consentState").asText(),
                "no consent record on the modern path");

        CurrentUser assigned = new CurrentUser(techA, "tech.a@truereport.test",
                "TECHNICIAN", workshopAId(), null);
        ReportStatusDto status = reportService.technicianStatus(assigned, jobId);
        assertEquals("RPT-FX4M-" + RUN, status.reportNumber());
        assertEquals("QUEUED", status.generationStatus());
        assertFalse(status.ready());

        CurrentUser stranger = new CurrentUser(userId("platform@truereport.test"),
                "platform@truereport.test", "TECHNICIAN", workshopAId(), null);
        ApiException reassigned = assertThrows(ApiException.class,
                () -> reportService.technicianStatus(stranger, jobId));
        assertEquals("JOB_REASSIGNED", reassigned.code());

        // Creator branch: tech created the job but is not the assignee.
        UUID creatorJob = insertLegacyJob("FINALIZED", userId("platform@truereport.test"), techA);
        insertSnapshot(creatorJob);
        json("GET", path(creatorJob), wsA, null);
        ReportStatusDto creatorStatus = reportService.technicianStatus(assigned, creatorJob);
        assertEquals(1, creatorStatus.version());

        // No report yet for this job: technician status is a plain 404.
        UUID bareJob = insertLegacyJob("FINALIZED", techA, userId("admin.a@truereport.test"));
        ApiException missing = assertThrows(ApiException.class,
                () -> reportService.technicianStatus(assigned, bareJob));
        assertEquals("NOT_FOUND", missing.code());

        ApiException unknown = assertThrows(ApiException.class,
                () -> reportService.technicianStatus(assigned, UUID.randomUUID()));
        assertEquals("NOT_FOUND", unknown.code());
    }

    @AfterEach
    void cleanup() {
        for (UUID jobId : jobIds) {
            try {
                String key = jobId.toString();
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
                    executeForeignKeysOff(sql, jobId.toString());
                } catch (RuntimeException ignored) {
                }
            }
        }
    }
}
