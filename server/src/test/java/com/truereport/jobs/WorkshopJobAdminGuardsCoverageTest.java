package com.truereport.jobs;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest;
import com.truereport.reports.ReportSnapshot;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.support.TestCredentials;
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

import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (workshop jobs): WorkshopJobAdminService guard branches not
 * covered by WorkshopJobAdminCoverageTest — list search/date filters and
 * dashboard clamping, PUT update contract, assign/unassign/reschedule/
 * consent/cancel guards, approve approver + safety-cap guards, reject
 * comment variants, acknowledge/close happy path, the publish lifecycle
 * (link/rotate/unpublish/revoke/QR/documents), review evidence +
 * signature content, submission integrity, and notification reads.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class WorkshopJobAdminGuardsCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private ObjectStorage storage;
    @Autowired
    private WorkshopJobAdminService adminService;
    @Autowired
    private PlatformJobStore platformJobs;
    @Autowired
    private PlatformJobTokenService platformTokens;

    @LocalServerPort
    private int port;

    private final List<String> jobIds = new ArrayList<>();
    private final List<String> storageKeys = new ArrayList<>();
    private String workshopAId;
    private String techAId;
    private String templateVersionId;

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

    private ResponseEntity<String> raw(String method, String path, String token, Object body,
                                       String idem) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PATCH" -> client().patch().uri(path).contentType(MediaType.APPLICATION_JSON);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        if (idem != null) {
            req.header("Idempotency-Key", idem);
        }
        var spec = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return spec.retrieve().toEntity(String.class);
    }

    private JsonNode json(String method, String path, String token, Object body) {
        return read(raw(method, path, token, body, null).getBody());
    }

    private JsonNode json(String method, String path, String token, Object body, String idem) {
        return read(raw(method, path, token, body, idem).getBody());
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

    private void expectFailContaining(String fragment, int status, Runnable action) {
        try {
            action.run();
            fail("expected failure containing " + fragment);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(fragment), e.getResponseBodyAsString());
        }
    }

    private static String bytesToUuid(byte[] bytes) {
        ByteBuffer bb = ByteBuffer.wrap(bytes);
        return new UUID(bb.getLong(), bb.getLong()).toString();
    }

    private void setupIds() {
        if (workshopAId != null) {
            return;
        }
        Object wid = jdbc.queryForObject(
                "SELECT id FROM workshops WHERE name = 'Workshop A'", Object.class);
        workshopAId = wid instanceof byte[] b ? bytesToUuid(b) : String.valueOf(wid);
        Object tid = jdbc.queryForObject(
                "SELECT id FROM users WHERE email_normalized = 'tech.a@truereport.test'", Object.class);
        techAId = tid instanceof byte[] b ? bytesToUuid(b) : String.valueOf(tid);
        templateVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions WHERE status = 'PUBLISHED' LIMIT 1",
                String.class);
    }

    private String insertJobFull(String suffix, String status, String reviewStatus,
                                 String publicationStatus, String assignedTech, boolean consent) {
        setupIds();
        String job = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_email,
                 customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                 vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                 consent_granted, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                job,
                workshopAId,
                "FX4G" + suffix + RUN,
                status,
                reviewStatus,
                publicationStatus,
                templateVersionId,
                assignedTech,
                pii.encrypt("Job Owner"),
                pii.encrypt("owner@truereport.test"),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                consent,
                UUID.randomUUID().toString());
        jobIds.add(job);
        return job;
    }

    private String insertJob(String suffix, String status, String assignedTech, boolean consent) {
        return insertJobFull(suffix, status, "NOT_SUBMITTED", "UNPUBLISHED", assignedTech, consent);
    }

    private int versionOf(String token, String jobId) {
        return json("GET", "/api/v1/workshop/jobs/" + jobId, token, null).path("version").asInt();
    }

    private Map<String, Object> validUpdateBody(int version) {
        Map<String, Object> body = new HashMap<>();
        body.put("customerName", "Updated Owner");
        body.put("customerPhone", "+971500000003");
        body.put("customerEmail", "updated@truereport.test");
        body.put("vehicleVin", "9BWZZZ377VT123458");
        body.put("vehicleMake", "Toyota");
        body.put("vehicleModel", "Corolla");
        body.put("vehicleYear", 2021);
        body.put("vehiclePlate", "FX4UPD");
        body.put("odometerValue", 43000);
        body.put("odometerUnit", "KM");
        body.put("transmission", "AUTOMATIC");
        body.put("fuelType", "PETROL");
        body.put("preferredLanguage", "en");
        body.put("version", version);
        return body;
    }

    @Test
    void listFiltersDashboardClampsAndPutUpdate() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-LST", "DRAFT", null, false);

        expectFail("INVALID_FILTER", 400,
                () -> raw("GET", "/api/v1/workshop/jobs?status=BOGUS", wsA, null, null));
        assertTrue(json("GET", "/api/v1/workshop/jobs?search=FX4G-LST" + RUN, wsA, null)
                .toString().contains(jobId));
        assertTrue(!json("GET", "/api/v1/workshop/jobs?search=FX4G-LST" + RUN + "&from=2999-01-01",
                wsA, null).toString().contains(jobId), "date window excludes the job");
        assertTrue(json("GET", "/api/v1/workshop/jobs?from=2000-01-01&to=2999-01-01&search="
                + "FX4G-LST" + RUN, wsA, null).toString().contains(jobId));

        assertEquals(1, json("GET", "/api/v1/workshop/dashboard?days=0", wsA, null)
                .path("days").asInt(), "window clamps to at least one day");
        assertEquals(90, json("GET", "/api/v1/workshop/dashboard?days=999", wsA, null)
                .path("days").asInt(), "window clamps to ninety days");

        JsonNode updated = json("PUT", "/api/v1/workshop/jobs/" + jobId, wsA,
                validUpdateBody(versionOf(wsA, jobId)));
        assertEquals("Updated Owner", updated.path("customerName").asText());

        Map<String, Object> stale = validUpdateBody(versionOf(wsA, jobId) + 5);
        expectFail("VERSION_CONFLICT", 409,
                () -> raw("PUT", "/api/v1/workshop/jobs/" + jobId, wsA, stale, null));

        String pendingJob = insertJob("-PUT", "PENDING_REVIEW", techAId, true);
        expectFail("JOB_NOT_EDITABLE", 409, () -> raw("PUT",
                "/api/v1/workshop/jobs/" + pendingJob, wsA,
                validUpdateBody(versionOf(wsA, pendingJob)), null));
    }

    @Test
    void assignUnassignRescheduleConsentCancelGuards() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-ASG", "DRAFT", null, false);

        expectFail("ASSIGNMENT_INVALID", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/assign", wsA,
                Map.of("technicianId", " ", "version", versionOf(wsA, jobId)), null));
        expectFail("TECHNICIAN_NOT_FOUND", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/assign", wsA,
                Map.of("technicianId", UUID.randomUUID().toString(),
                        "version", versionOf(wsA, jobId)), null));
        expectFail("JOB_NOT_ASSIGNABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/unassign", wsA,
                Map.of("reason", "no one assigned", "version", versionOf(wsA, jobId)), null));

        json("POST", "/api/v1/workshop/jobs/" + jobId + "/assign", wsA,
                Map.of("technicianId", techAId, "version", versionOf(wsA, jobId)), null);
        expectFail("JOB_ALREADY_ASSIGNED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/assign", wsA,
                Map.of("technicianId", techAId, "version", versionOf(wsA, jobId)), null));
        expectFail("REASON_REQUIRED", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/unassign", wsA,
                Map.of("version", versionOf(wsA, jobId)), null));

        String published = insertJob("-ASG2", "PUBLISHED", techAId, true);
        expectFail("JOB_NOT_ASSIGNABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + published + "/assign", wsA,
                Map.of("technicianId", techAId, "version", versionOf(wsA, published)), null));

        expectFail("SCHEDULE_IN_PAST", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reschedule", wsA,
                Map.of("scheduledAt", "2000-01-01T00:00:00Z", "reason", "move",
                        "version", versionOf(wsA, jobId)), null));
        String inProgress = insertJob("-ASG3", "IN_PROGRESS", techAId, true);
        expectFail("JOB_NOT_SCHEDULABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + inProgress + "/reschedule", wsA,
                Map.of("scheduledAt", "2999-01-01T00:00:00Z", "reason", "move",
                        "version", versionOf(wsA, inProgress)), null));

        String cancelled = insertJob("-ASG4", "CANCELLED", null, true);
        expectFail("JOB_CONSENT_NOT_EDITABLE", 409, () -> raw("PUT",
                "/api/v1/workshop/jobs/" + cancelled + "/consent", wsA,
                Map.of("consentGranted", true, "version", versionOf(wsA, cancelled)), null));
        expectFailContaining("CONSENT", 422, () -> raw("PUT",
                "/api/v1/workshop/jobs/" + jobId + "/consent", wsA,
                Map.of("version", versionOf(wsA, jobId)), null));

        expectFail("JOB_ALREADY_CANCELLED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + cancelled + "/cancel", wsA,
                Map.of("reason", "again", "version", versionOf(wsA, cancelled)), null));
        expectFail("JOB_NOT_CANCELLABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + published + "/cancel", wsA,
                Map.of("reason", "nope", "version", versionOf(wsA, published)), null));
        expectFail("CANCEL_REASON_REQUIRED", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/cancel", wsA,
                Map.of("version", versionOf(wsA, jobId)), null));
    }

    @Test
    void approveGuardsApproverAndSafetyCap() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-APR", "PENDING_REVIEW", techAId, true);
        jdbc.update("UPDATE platform_jobs SET safety_cap_reason = 'cap fx4' WHERE id = ?", jobId);

        // Approver must not be the assigned technician (service-level guard).
        CurrentUser techAsAdmin = new CurrentUser(UUID.fromString(techAId),
                "tech.a@truereport.test", "WORKSHOP_ADMIN", UUID.fromString(workshopAId), null);
        ApiException approver = assertThrows(ApiException.class,
                () -> adminService.approve(techAsAdmin, jobId,
                        new ApproveJobRequest(null, null, versionOf(wsA, jobId)), null));
        assertEquals("APPROVER_IS_TECHNICIAN", approver.code());

        expectFail("SCORE_SNAPSHOT_IMMUTABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/approve", wsA,
                Map.of("version", versionOf(wsA, jobId), "safetyCapReason", "different cap"), null));
        // Matching cap reason passes the guard and reaches checklist evaluation.
        expectFail("APPROVAL_CHECKLIST_INCOMPLETE", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/approve", wsA,
                Map.of("version", versionOf(wsA, jobId), "safetyCapReason", "cap fx4"), null));
    }

    @Test
    void rejectCommentVariantsAndAcknowledgeCloseHappyPath() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-REJ", "PENDING_REVIEW", techAId, true);

        expectFail("REVIEW_COMMENT_INVALID", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reject", wsA,
                Map.of("reason", "needs work", "version", versionOf(wsA, jobId),
                        "itemComments", List.of(
                                Map.of("itemCode", "BRK-PAD-01", "comment", "fix"),
                                Map.of("itemCode", "BRK-PAD-01", "comment", "again"))), null));
        expectFail("REVIEW_COMMENT_INVALID", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reject", wsA,
                Map.of("reason", "needs work", "version", versionOf(wsA, jobId),
                        "itemComments", List.of(
                                Map.of("itemCode", "BRK-PAD-01", "comment", " "))), null));
        expectFail("REVIEW_COMMENT_INVALID", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reject", wsA,
                Map.of("reason", "needs work", "version", versionOf(wsA, jobId),
                        "itemComments", List.of(
                                Map.of("itemCode", "BRK-PAD-01",
                                        "comment", "x".repeat(2001)))), null));

        String approvedJob = insertJobFull("-ACK", "APPROVED", "APPROVED", "UNPUBLISHED",
                techAId, true);
        JsonNode acked = json("POST", "/api/v1/workshop/jobs/" + approvedJob + "/acknowledge",
                wsA, Map.of("reason", "received", "version", versionOf(wsA, approvedJob)));
        assertNotNull(acked.path("acknowledgedAt").asText(null));
        JsonNode ackedAgain = json("POST", "/api/v1/workshop/jobs/" + approvedJob + "/acknowledge",
                wsA, Map.of("reason", "again", "version", versionOf(wsA, approvedJob)));
        assertEquals(acked.path("acknowledgedAt").asText(),
                ackedAgain.path("acknowledgedAt").asText(), "re-acknowledge is a no-op read");

        JsonNode closed = json("POST", "/api/v1/workshop/jobs/" + approvedJob + "/close",
                wsA, Map.of("reason", "done", "version", versionOf(wsA, approvedJob)));
        assertEquals("CLOSED", closed.path("status").asText());
    }

    private String platformSnapshotJson() throws Exception {
        ReportSnapshot.ItemSnapshot item = new ReportSnapshot.ItemSnapshot(
                "ITM-01", "Brake pedal", "", "Press pedal", "", "Brake pedal", "Press pedal",
                "Min 10mm", "NO_ISSUE_OBSERVED", "", "", "", "", "",
                List.of(), List.of(), null, "");
        ReportSnapshot snapshot = new ReportSnapshot(
                "RPT-FX4G-" + RUN, 1, "2026-12-13T10:00:00Z", "2026-12-13T10:00:00Z",
                new ReportSnapshot.Vehicle("Toyota", "Yaris", 2022, "****3456", 100, "KM",
                        "SEDAN", "AUTOMATIC", "PETROL"),
                new ReportSnapshot.Inspection("FULL", 1, "2026-12-13T10:00:00Z"),
                new ReportSnapshot.Workshop("Workshop A", "Main"),
                new ReportSnapshot.Technician("QA Technician"),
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

    private String publishAndAssertLink(String wsA, String jobId) throws Exception {
        String snapshotJson = platformSnapshotJson();
        platformJobs.insertReportVersion(jobId, 1, snapshotJson, platformTokens.hash(snapshotJson),
                UUID.randomUUID().toString());
        JsonNode published = json("POST", "/api/v1/workshop/jobs/" + jobId + "/publish",
                wsA, Map.of(), "fx4-publish-" + RUN + jobId);
        assertEquals("ACTIVE", published.path("status").asText(), published.toString());
        assertTrue(published.path("publicUrl").asText().contains("/r/"), published.toString());
        return published.path("publicUrl").asText();
    }

    @Test
    void publishLifecycleGuardsAndHappyPath() throws Exception {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");

        String draft = insertJob("-PUB0", "DRAFT", null, true);
        expectFail("JOB_NOT_APPROVED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + draft + "/publish", wsA, Map.of(), null));

        String noConsent = insertJobFull("-PUB1", "APPROVED", "APPROVED", "UNPUBLISHED",
                techAId, false);
        expectFail("CONSENT_REQUIRED", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + noConsent + "/publish", wsA, Map.of(), null));

        String noVersion = insertJobFull("-PUB2", "APPROVED", "APPROVED", "UNPUBLISHED",
                techAId, true);
        expectFail("REPORT_VERSION_MISSING", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + noVersion + "/publish", wsA, Map.of(), null));

        String jobId = insertJobFull("-PUB3", "APPROVED", "APPROVED", "UNPUBLISHED", techAId, true);
        String publicUrl = publishAndAssertLink(wsA, jobId);

        JsonNode linkNow = json("GET", "/api/v1/workshop/jobs/" + jobId + "/public-link",
                wsA, null);
        assertEquals("ACTIVE", linkNow.path("status").asText());
        assertEquals(true, linkNow.path("pdfDownloadEnabled").asBoolean());

        JsonNode republished = json("POST", "/api/v1/workshop/jobs/" + jobId + "/publish",
                wsA, Map.of("pdfDownloadEnabled", false));
        assertEquals("ACTIVE", republished.path("status").asText());
        assertEquals(false, republished.path("pdfDownloadEnabled").asBoolean(),
                "re-publish toggles the existing link flag");

        ResponseEntity<byte[]> qr = client().get()
                .uri("/api/v1/workshop/jobs/" + jobId + "/qr")
                .header("Authorization", "Bearer " + wsA)
                .retrieve().toEntity(byte[].class);
        assertEquals(200, qr.getStatusCode().value());
        assertTrue(qr.getBody() != null && qr.getBody().length > 8
                && (qr.getBody()[0] & 0xFF) == 0x89 && qr.getBody()[1] == 'P', "QR is a PNG");

        JsonNode rotated = json("POST", "/api/v1/workshop/jobs/" + jobId + "/rotate-token",
                wsA, null);
        assertTrue(!rotated.path("publicUrl").asText().equals(publicUrl), "rotation changes token");

        JsonNode documents = json("GET", "/api/v1/workshop/jobs/" + jobId + "/documents",
                wsA, null);
        assertTrue(documents.isArray() && documents.size() >= 1, documents.toString());
        String documentId = documents.get(0).path("id").asText();
        ResponseEntity<byte[]> pdf = client().get()
                .uri("/api/v1/workshop/jobs/" + jobId + "/documents/" + documentId + "/content")
                .header("Authorization", "Bearer " + wsA)
                .retrieve().toEntity(byte[].class);
        assertTrue(pdf.getBody() != null && pdf.getBody()[0] == '%', "document content is PDF");
        expectFail("DOCUMENT_NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/workshop/jobs/" + jobId + "/documents/" + UUID.randomUUID() + "/content",
                wsA, null, null));

        json("POST", "/api/v1/workshop/jobs/" + jobId + "/unpublish",
                wsA, Map.of("reason", "fx4 unpublish"));
        assertEquals("UNPUBLISHED", json("GET", "/api/v1/workshop/jobs/" + jobId, wsA, null)
                .path("publicationStatus").asText());
        expectFail("JOB_NOT_PUBLISHED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/rotate-token", wsA, null, null));
        expectFail("LINK_NOT_ACTIVE", 409,
                () -> raw("GET", "/api/v1/workshop/jobs/" + jobId + "/qr", wsA, null, null));

        String revokeJob = insertJobFull("-PUB4", "APPROVED", "APPROVED", "UNPUBLISHED",
                techAId, true);
        publishAndAssertLink(wsA, revokeJob);
        json("POST", "/api/v1/workshop/jobs/" + revokeJob + "/revoke",
                wsA, Map.of("reason", "fx4 revoke"));
        assertEquals("REVOKED", json("GET", "/api/v1/workshop/jobs/" + revokeJob, wsA, null)
                .path("publicationStatus").asText());
    }

    @Test
    void documentsRetryAndChecklistReads() throws Exception {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");

        String noVersion = insertJobFull("-DOC0", "APPROVED", "APPROVED", "UNPUBLISHED",
                techAId, true);
        expectFail("REPORT_VERSION_MISSING", 404, () -> raw("POST",
                "/api/v1/workshop/jobs/" + noVersion + "/documents/REPORT_PDF/retry",
                wsA, null, null));
        assertTrue(json("GET", "/api/v1/workshop/jobs/" + noVersion + "/documents", wsA, null)
                .isArray());

        String jobId = insertJobFull("-DOC1", "APPROVED", "APPROVED", "UNPUBLISHED", techAId, true);
        String snapshotJson = platformSnapshotJson();
        String versionId = platformJobs.insertReportVersion(jobId, 1, snapshotJson,
                platformTokens.hash(snapshotJson), UUID.randomUUID().toString());
        JsonNode checklist = json("GET", "/api/v1/workshop/jobs/" + jobId + "/publish-checklist",
                wsA, null);
        assertTrue(checklist.path("items").isArray(), checklist.toString());
        assertEquals(false, checklist.path("documentsReady").asBoolean());

        String docType = jdbc.queryForObject(
                "SELECT code FROM platform_document_types WHERE status = 'ACTIVE' LIMIT 1",
                String.class);
        String docId = platformJobs.insertDocument(versionId, docType, "en");
        jdbc.update("UPDATE platform_report_documents SET status = 'FAILED', error = 'fx4 boom' "
                + "WHERE id = ?", docId);
        JsonNode retried = json("POST",
                "/api/v1/workshop/jobs/" + jobId + "/documents/" + docType + "/retry", wsA, null);
        assertTrue(retried.toString().contains(docId), retried.toString());

        String olderVersion = platformJobs.insertReportVersion(jobId, 0, snapshotJson,
                platformTokens.hash(snapshotJson), UUID.randomUUID().toString());
        String olderDoc = platformJobs.insertDocument(olderVersion, docType, "en");
        expectFail("DOCUMENT_NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/workshop/jobs/" + jobId + "/documents/" + olderDoc + "/content",
                wsA, null, null));
    }

    @Test
    void reviewContentSubmissionsAndNotifications() throws Exception {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-REV2", "PENDING_REVIEW", techAId, true);

        // Evidence content: verified asset row + stored bytes.
        byte[] jpeg = "fx4-review-jpeg".getBytes(StandardCharsets.UTF_8);
        String evKey = "fx4-review-" + RUN + "/ev.jpg";
        storage.put(evKey, jpeg, "image/jpeg");
        storageKeys.add(evKey);
        String itemVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_item_versions LIMIT 1", String.class);
        jdbc.update("""
                INSERT INTO platform_evidence_assets
                    (id, job_id, item_version_id, item_code, type, status, mime, storage_key,
                     bytes, sha256, captured_at, capture_source, quality_status,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, 'BRK-PAD-01', 'PHOTO', 'VERIFIED', 'image/jpeg', ?, ?, ?,
                        UTC_TIMESTAMP(6), 'CAMERA', 'PASS',
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                UUID.randomUUID().toString(), jobId, itemVersionId, evKey, jpeg.length,
                HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(jpeg)));
        String evidenceId = jdbc.queryForObject(
                "SELECT id FROM platform_evidence_assets WHERE job_id = ? AND storage_key = ?",
                String.class, jobId, evKey);
        ResponseEntity<byte[]> content = client().get()
                .uri("/api/v1/workshop/jobs/" + jobId + "/evidence/" + evidenceId + "/content")
                .header("Authorization", "Bearer " + wsA)
                .retrieve().toEntity(byte[].class);
        assertTrue(java.util.Arrays.equals(jpeg, content.getBody()));
        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/workshop/jobs/" + jobId + "/evidence/" + UUID.randomUUID() + "/content",
                wsA, null, null));

        // Signature content.
        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/workshop/jobs/" + jobId + "/signature/content", wsA, null, null));
        String sigKey = "fx4-review-" + RUN + "/sig.png";
        storage.put(sigKey, jpeg, "image/png");
        storageKeys.add(sigKey);
        jdbc.update("""
                INSERT INTO platform_job_signatures
                    (id, job_id, signer_user_id, signer_name, signed_at, device_id, method,
                     storage_key, signature_hash, created_at)
                VALUES (?, ?, ?, 'Fx4 Tech', UTC_TIMESTAMP(6), 'dev', 'DRAWN', ?, ?, UTC_TIMESTAMP(6))
                """,
                UUID.randomUUID().toString(), jobId, techAId, sigKey,
                HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(jpeg)));
        ResponseEntity<byte[]> signature = client().get()
                .uri("/api/v1/workshop/jobs/" + jobId + "/signature/content")
                .header("Authorization", "Bearer " + wsA)
                .retrieve().toEntity(byte[].class);
        assertTrue(java.util.Arrays.equals(jpeg, signature.getBody()));

        // Submissions integrity: bad hash -> 409, good hash -> mapped findings.
        String badSubmissionId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_job_submissions
                    (id, job_id, revision, snapshot_json, snapshot_hash, submitted_by, submitted_at)
                VALUES (?, ?, 1, ?, ?, 'fx4', UTC_TIMESTAMP(6))
                """,
                badSubmissionId, jobId, "{\"findings\":[],\"score\":100}",
                "0".repeat(64));
        expectFail("SUBMISSION_INTEGRITY_FAILED", 409, () -> raw("GET",
                "/api/v1/workshop/jobs/" + jobId + "/submissions", wsA, null, null));
        jdbc.update("DELETE FROM platform_job_submissions WHERE id = ?", badSubmissionId);

        String goodJson = "{\"findings\":[{\"itemCode\":\"BRK-PAD-01\","
                + "\"resultCode\":\"DEFECT_FOUND\",\"score\":40,"
                + "\"notesEn\":\"worn\",\"notesAr\":\"\",\"issueValues\":[],\"measurements\":[]}],"
                + "\"score\":{\"score\":40,\"grade\":\"C\"}}";
        jdbc.update("""
                INSERT INTO platform_job_submissions
                    (id, job_id, revision, snapshot_json, snapshot_hash, submitted_by, submitted_at)
                VALUES (?, ?, 2, ?, ?, 'fx4', UTC_TIMESTAMP(6))
                """,
                UUID.randomUUID().toString(), jobId, goodJson, platformTokens.hash(goodJson));
        JsonNode submissions = json("GET", "/api/v1/workshop/jobs/" + jobId + "/submissions",
                wsA, null);
        assertTrue(submissions.toString().contains("BRK-PAD-01"), submissions.toString());

        // Notifications: unknown read -> 404; own inbox reads back.
        JsonNode inbox = json("GET", "/api/v1/workshop/notifications", wsA, null);
        assertTrue(inbox.isArray(), inbox.toString());
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/workshop/notifications/" + UUID.randomUUID() + "/read", wsA, null, null));
    }

    @AfterEach
    void cleanup() {
        for (String key : storageKeys) {
            try {
                storage.delete(key);
            } catch (RuntimeException ignored) {
            }
        }
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    for (String table : List.of(
                            "platform_job_assignments", "platform_job_status_history",
                            "platform_job_approvals", "platform_review_comments",
                            "platform_notifications", "platform_evidence_assets",
                            "platform_job_signatures", "platform_job_submissions",
                            "platform_job_media", "platform_job_results",
                            "platform_job_checklists", "platform_report_documents",
                            "platform_public_links", "platform_report_versions")) {
                        try {
                            jdbc.update("DELETE FROM " + table + " WHERE job_id = ?", jobId);
                        } catch (RuntimeException ignored) {
                        }
                    }
                    try {
                        jdbc.update("DELETE FROM platform_notifications WHERE payload LIKE ?",
                                "%" + jobId + "%");
                    } catch (RuntimeException ignored) {
                    }
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
