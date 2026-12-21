package com.truereport.reports;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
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

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (reports + public links): ReportService clean-platform path
 * branches — generation status derivation from document rows, retry/pdf
 * readiness guards, link activate/revoke/pdf-toggle lifecycle, summary
 * derivation for legacy snapshots, language fill-in, cross-tenant and
 * role guards.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ReportServiceCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PlatformJobStore platformJobs;
    @Autowired
    private PlatformJobTokenService tokens;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private ObjectStorage storage;

    @LocalServerPort
    private int port;

    private final List<String> jobIds = new ArrayList<>();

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

    private String workshopAId() {
        // workshops.id is BINARY(16); platform_jobs.workshop_id stores the
        // canonical UUID string. HEX + manual dashing avoids charset garbage.
        String hex = jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class);
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-" + hex.substring(12, 16)
                + "-" + hex.substring(16, 20) + "-" + hex.substring(20);
    }

    private String minimalSnapshotJson(boolean withSummary, String language) throws Exception {
        ReportSnapshot.ItemSnapshot ok = new ReportSnapshot.ItemSnapshot(
                "ENG-OIL-01", "Engine Oil", null, null, null, "Engine Oil Condition",
                "Checked ok", "", "NO_ISSUE_OBSERVED", null, "All good", "en",
                null, "", List.of(), List.of());
        ReportSnapshot.ItemSnapshot defect = new ReportSnapshot.ItemSnapshot(
                "BRK-01", "Brake Pads", null, null, null, "Brake Pad Thickness",
                "Worn out", "", "DEFECT_FOUND", "SAFETY_CRITICAL", "Metal on metal", "en",
                "WORN", "Replace now", List.of(), List.of());
        ReportSnapshot.Category category = new ReportSnapshot.Category(
                "Engine", null, "Engine", List.of(ok, defect));
        ReportSnapshot snapshot = new ReportSnapshot(
                "RPT-FX4-" + RUN, 1, "2026-12-13T10:00:00", "2026-12-13T10:05:00",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "***KDE1",
                        10000, "KM", "SUV", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 2, "2026-12-13T09:50:00"),
                new ReportSnapshot.Workshop("Workshop A", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
                "QA Customer", new ReportSnapshot.Coverage(2, 2, 2, 0, 0, 0),
                withSummary ? new ReportSnapshot.Summary(1, 1, 1, 100.0) : null,
                73, "C", false, null,
                List.of(defect), List.of(category), List.of(), List.of(), "Disclaimer",
                "abc123hash", language);
        return objectMapper.writeValueAsString(snapshot);
    }

    private String insertJob(String suffix) {
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String job = UUID.randomUUID().toString();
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
                job,
                workshopAId(),
                "FX4R" + suffix + RUN,
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Report Owner"),
                pii.encrypt("owner@truereport.test"),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        jobIds.add(job);
        return job;
    }

    private String insertVersion(String jobId, boolean withSummary, String language) throws Exception {
        String snapshotJson = minimalSnapshotJson(withSummary, language);
        return platformJobs.insertReportVersion(
                jobId, 1, snapshotJson, tokens.hash(snapshotJson), UUID.randomUUID().toString());
    }

    private String reportPath(String jobId) {
        return "/api/v1/workshop/jobs/" + jobId + "/report";
    }

    @Test
    void generationStatusDerivesFromDocumentRows() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-GEN");
        String versionId = insertVersion(jobId, true, "en");

        JsonNode admin = json("GET", reportPath(jobId), wsA, null);
        assertEquals("READY", admin.path("generationStatus").asText(), admin.toString());
        assertEquals("PENDING_CONSENT", admin.path("linkState").asText());
        assertEquals("GRANTED", admin.path("consentState").asText());
        assertEquals("RPT-FX4-" + RUN, admin.path("content").path("reportNumber").asText());

        String docId = platformJobs.insertDocument(versionId, "REPORT_PDF", "en");
        jdbc.update("UPDATE platform_report_documents SET status = 'GENERATING' WHERE id = ?", docId);
        assertEquals("GENERATING",
                json("GET", reportPath(jobId), wsA, null).path("generationStatus").asText());

        jdbc.update("UPDATE platform_report_documents SET status = 'FAILED', error = 'render boom' WHERE id = ?",
                docId);
        JsonNode failed = json("GET", reportPath(jobId), wsA, null);
        assertEquals("FAILED", failed.path("generationStatus").asText());
        assertEquals("render boom", failed.path("generationError").asText());
    }

    @Test
    void retryAndPdfReadinessGuards() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");

        String bareJob = insertJob("-BARE");
        expectFail("REPORT_NOT_READY", 409,
                () -> raw("POST", reportPath(bareJob) + "/retry", wsA, null));
        expectFail("REPORT_NOT_READY", 409,
                () -> raw("GET", reportPath(bareJob) + "/pdf", wsA, null));

        String jobId = insertJob("-OK");
        String versionId = insertVersion(jobId, true, "en");
        JsonNode retried = json("POST", reportPath(jobId) + "/retry", wsA, null);
        assertEquals("READY", retried.path("generationStatus").asText());

        JsonNode link = json("POST", reportPath(jobId) + "/link", wsA, null);
        assertEquals("ACTIVE", link.path("state").asText());
        assertTrue(link.path("publicUrl").asText().contains("/r/"), link.toString());

        // REP-01: an active link over an unrenderable snapshot is not a ready PDF.
        jdbc.update("UPDATE platform_report_versions SET snapshot_json = '{}' WHERE id = ?", versionId);
        JsonNode empty = json("GET", reportPath(jobId), wsA, null);
        assertEquals(false, empty.path("pdfReady").asBoolean(), empty.toString());
        expectFail("REPORT_NOT_READY", 409,
                () -> raw("GET", reportPath(jobId) + "/pdf", wsA, null));
        jdbc.update("UPDATE platform_report_versions SET snapshot_json = ? WHERE id = ?",
                minimalSnapshotJson(true, "en"), versionId);

        ResponseEntity<byte[]> pdf = client().get().uri(reportPath(jobId) + "/pdf")
                .header("Authorization", "Bearer " + wsA).retrieve().toEntity(byte[].class);
        assertEquals(200, pdf.getStatusCode().value());
        assertTrue(pdf.getBody() != null && pdf.getBody().length > 4
                && pdf.getBody()[0] == '%' && pdf.getBody()[1] == 'P'
                && pdf.getBody()[2] == 'D' && pdf.getBody()[3] == 'F', "PDF magic bytes expected");
    }

    @Test
    void linkRevokeAndPdfToggleLifecycle() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-LNK");
        insertVersion(jobId, true, "en");

        // No link yet: toggle 409s, revoke with bad reason 422s before lookup effects.
        expectFail("LINK_NOT_CREATED", 409, () -> raw("PUT",
                reportPath(jobId) + "/pdf-download", wsA, Map.of("enabled", true)));
        expectFail("REVOCATION_REASON_INVALID", 422, () -> raw("POST",
                reportPath(jobId) + "/link/revoke", wsA,
                Map.of("reasonCode", "WHIMSY", "note", "probe")));

        json("POST", reportPath(jobId) + "/link", wsA, null);

        JsonNode toggled = json("PUT", reportPath(jobId) + "/pdf-download", wsA,
                Map.of("enabled", false));
        assertEquals(false, toggled.path("pdfDownloadEnabled").asBoolean());
        JsonNode toggledBack = json("PUT", reportPath(jobId) + "/pdf-download", wsA,
                Map.of("enabled", true));
        assertEquals(true, toggledBack.path("pdfDownloadEnabled").asBoolean());

        JsonNode revoked = json("POST", reportPath(jobId) + "/link/revoke", wsA,
                Map.of("reasonCode", "PRIVACY", "note", "fulltest probe"));
        assertEquals("REVOKED", revoked.path("state").asText());
        String dbStatus = jdbc.queryForObject(
                "SELECT status FROM platform_public_links WHERE job_id = ? ORDER BY created_at DESC LIMIT 1",
                String.class, jobId);
        assertEquals("REVOKED", dbStatus);
    }

    @Test
    void summaryIsDerivedForLegacySnapshotsAndLanguageFilled() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-SUM");
        insertVersion(jobId, false, null);
        jdbc.update("UPDATE platform_jobs SET preferred_language = 'es' WHERE id = ?", jobId);

        JsonNode admin = json("GET", reportPath(jobId), wsA, null);
        JsonNode summary = admin.path("content").path("summary");
        assertTrue(summary.isObject(), admin.path("content").toString());
        assertEquals(1, summary.path("passedCount").asInt(), summary.toString());
        assertEquals(1, summary.path("safetyCriticalCount").asInt(), summary.toString());
        assertEquals(100.0, summary.path("coveragePercent").asDouble());
        assertEquals("es", admin.path("content").path("language").asText());
    }

    @Test
    void crossTenantTechRoleAndUnknownJobGuards() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        String wsB = tokenOf("admin.b@truereport.test");
        String tech = tokenOf("tech.a@truereport.test");
        String jobId = insertJob("-X");
        insertVersion(jobId, true, "en");

        expectFail("NOT_FOUND", 404, () -> raw("GET", reportPath(jobId), wsB, null));
        expectFail("FORBIDDEN", 403, () -> raw("GET", reportPath(jobId), tech, null));
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", reportPath(UUID.randomUUID().toString()), wsA, null));
        expectFail("UNAUTHENTICATED", 401,
                () -> raw("GET", reportPath(jobId), null, null));
    }

    @Test
    void retryWithLanguageCreatesNewVersionsAndKeepsHistory() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-LANG");
        String versionId = insertVersion(jobId, true, "en");
        String linkId = platformJobs.insertLink(jobId, versionId, tokens.hash("tok"),
                tokens.encrypt("tok"), true);

        // Stand-in for the already-generated artifact of version 1.
        byte[] oldPdf = "%PDF-OLD-VERSION".getBytes(StandardCharsets.UTF_8);
        String oldKey = "rec12/" + jobId + "/old.pdf";
        storage.put(oldKey, oldPdf, "application/pdf");
        String oldDocumentId = platformJobs.insertDocument(versionId, "REPORT_PDF", "en");
        platformJobs.markDocumentReady(oldDocumentId, oldKey, "application/pdf", oldPdf.length);

        Map<String, Object> oldVersion = jdbc.queryForMap(
                "SELECT version_no, snapshot_json, snapshot_hash FROM platform_report_versions"
                        + " WHERE id = ?", versionId);
        Map<String, Object> oldDocument = jdbc.queryForMap(
                "SELECT language, status, storage_key FROM platform_report_documents"
                        + " WHERE id = ?", oldDocumentId);

        int expectedVersion = 1;
        for (String language : List.of("ar", "es", "fr")) {
            expectedVersion++;
            JsonNode regenerated = json("POST", reportPath(jobId) + "/retry", wsA,
                    Map.of("language", language));
            assertEquals(expectedVersion, regenerated.path("version").asInt(),
                    regenerated.toString());
            assertEquals(language, regenerated.path("content").path("language").asText(),
                    regenerated.toString());

            String newVersionId = jdbc.queryForObject(
                    "SELECT id FROM platform_report_versions WHERE job_id = ? AND version_no = ?",
                    String.class, jobId, expectedVersion);
            Map<String, Object> newDocument = jdbc.queryForMap(
                    "SELECT language, status, storage_key FROM platform_report_documents"
                            + " WHERE report_version_id = ?", newVersionId);
            assertEquals(language, newDocument.get("language"));
            assertEquals("READY", newDocument.get("status"), String.valueOf(newDocument));
            assertNotEquals(oldKey, newDocument.get("storage_key"),
                    "a new version writes a new artifact");
            byte[] newPdf = storage.get((String) newDocument.get("storage_key"));
            assertTrue(newPdf.length > 4 && newPdf[0] == '%' && newPdf[1] == 'P'
                    && newPdf[2] == 'D' && newPdf[3] == 'F', "PDF magic bytes expected");
            // The active public link follows the regenerated version.
            assertEquals(newVersionId, jdbc.queryForObject(
                    "SELECT report_version_id FROM platform_public_links WHERE id = ?",
                    String.class, linkId));
        }

        // Historical version, document row and stored PDF are byte-identical.
        assertEquals(oldVersion, jdbc.queryForMap(
                "SELECT version_no, snapshot_json, snapshot_hash FROM platform_report_versions"
                        + " WHERE id = ?", versionId));
        assertEquals(oldDocument, jdbc.queryForMap(
                "SELECT language, status, storage_key FROM platform_report_documents"
                        + " WHERE id = ?", oldDocumentId));
        assertArrayEquals(oldPdf, storage.get(oldKey));
        assertEquals(3, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code = 'REPORT_GENERATED'"
                        + " AND entity_id = ?", Integer.class, jobId));
    }

    @Test
    void retryWithSameLanguageIsANoOp() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-NOOP");
        insertVersion(jobId, true, "en");

        JsonNode result = json("POST", reportPath(jobId) + "/retry", wsA,
                Map.of("language", "en"));

        assertEquals(1, result.path("version").asInt(), result.toString());
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_report_versions WHERE job_id = ?",
                Integer.class, jobId), "no duplicate version for the same language");
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_report_documents d JOIN platform_report_versions v"
                        + " ON v.id = d.report_version_id WHERE v.job_id = ?",
                Integer.class, jobId), "no document generated by a no-op");
    }

    @Test
    void retryWithUnknownLanguageIsUnprocessable() throws Exception {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-BADLANG");
        insertVersion(jobId, true, "en");

        expectFail("REPORT_LANGUAGE_INVALID", 422, () -> raw("POST",
                reportPath(jobId) + "/retry", wsA, Map.of("language", "zz")));
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_report_versions WHERE job_id = ?",
                Integer.class, jobId), "a rejected language creates no version");
    }

    @Test
    void retryWithLanguageIsRoleAndTenantScoped() throws Exception {
        String wsB = tokenOf("admin.b@truereport.test");
        String tech = tokenOf("tech.a@truereport.test");
        String jobId = insertJob("-LANGX");
        insertVersion(jobId, true, "en");

        expectFail("FORBIDDEN", 403, () -> raw("POST", reportPath(jobId) + "/retry",
                tech, Map.of("language", "ar")));
        expectFail("NOT_FOUND", 404, () -> raw("POST", reportPath(jobId) + "/retry",
                wsB, Map.of("language", "ar")));
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                reportPath(UUID.randomUUID().toString()) + "/retry", wsB,
                Map.of("language", "ar")));
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_report_versions WHERE job_id = ?",
                Integer.class, jobId), "neither rejected request created a version");
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    for (String key : jdbc.queryForList(
                            "SELECT d.storage_key FROM platform_report_documents d"
                                    + " JOIN platform_report_versions v ON v.id = d.report_version_id"
                                    + " WHERE v.job_id = ? AND d.storage_key IS NOT NULL",
                            String.class, jobId)) {
                        try {
                            storage.delete(key);
                        } catch (RuntimeException ignored) {
                        }
                    }
                    jdbc.update("DELETE FROM platform_report_documents WHERE report_version_id IN "
                            + "(SELECT id FROM platform_report_versions WHERE job_id = ?)", jobId);
                    jdbc.update("DELETE FROM platform_public_links WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_report_versions WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
