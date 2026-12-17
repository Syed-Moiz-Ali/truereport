package com.truereport.jobs;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.security.PiiCipher;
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

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (jobs lifecycle): WorkshopJobAdminService branches —
 * list/counts/dashboard reads, create validation + idempotency, patch
 * version/editable guards, assign/unassign, reschedule, consent, cancel,
 * and review-lifecycle state guards. Fixture jobs are SQL-inserted with
 * unique references and deleted afterwards.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class WorkshopJobAdminCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PiiCipher pii;

    @LocalServerPort
    private int port;

    private final List<String> jobIds = new ArrayList<>();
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
        RestClient.RequestHeadersSpec<?> req = switch (method) {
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

    private static String bytesToUuid(byte[] bytes) {
        java.nio.ByteBuffer bb = java.nio.ByteBuffer.wrap(bytes);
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

    private String insertJob(String suffix, String status, String assignedTech, boolean consent) {
        setupIds();
        String job = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_email,
                 customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                 vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                 consent_granted, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, ?, 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                job,
                workshopAId,
                "FX4J" + suffix + RUN,
                status,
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

    private int versionOf(String token, String jobId) {
        return json("GET", "/api/v1/workshop/jobs/" + jobId, token, null).path("version").asInt();
    }

    private Map<String, Object> validCreateBody() {
        Map<String, Object> body = new HashMap<>();
        body.put("templateVersionId", templateVersionId);
        body.put("customerName", "Create Owner");
        body.put("customerPhone", "+971500000002");
        body.put("customerEmail", "create@truereport.test");
        body.put("vehicleVin", "9BWZZZ377VT123457");
        body.put("vehicleMake", "Toyota");
        body.put("vehicleModel", "Corolla");
        body.put("vehicleYear", 2021);
        body.put("vehiclePlate", "FX4PLATE");
        body.put("odometerValue", 42000);
        body.put("odometerUnit", "KM");
        body.put("transmission", "AUTOMATIC");
        body.put("fuelType", "PETROL");
        body.put("preferredLanguage", "en");
        body.put("consentGranted", true);
        return body;
    }

    @Test
    void listCountsDashboardAndDetailReads() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String wsB = tokenOf("admin.b@truereport.test");
        String tech = tokenOf("tech.a@truereport.test");
        String jobId = insertJob("-LST", "DRAFT", null, false);

        JsonNode page = json("GET", "/api/v1/workshop/jobs?status=DRAFT&page=0&size=50", wsA, null);
        assertTrue(page.path("items").toString().contains(jobId), page.toString());
        assertTrue(page.path("total").asLong() >= 1);

        JsonNode counts = json("GET", "/api/v1/workshop/jobs/counts", wsA, null);
        assertTrue(counts.path("draft").asLong() >= 1, counts.toString());

        JsonNode dashboard = json("GET", "/api/v1/workshop/dashboard?days=7", wsA, null);
        assertTrue(dashboard.isObject(), dashboard.toString());

        JsonNode detail = json("GET", "/api/v1/workshop/jobs/" + jobId, wsA, null);
        assertEquals(jobId, detail.path("id").asText());
        assertEquals("DRAFT", detail.path("status").asText());

        expectFail("JOB_NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/workshop/jobs/" + jobId, wsB, null, null));
        expectFail("JOB_NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/workshop/jobs/" + UUID.randomUUID(), wsA, null, null));
        expectFail("FORBIDDEN", 403,
                () -> raw("GET", "/api/v1/workshop/jobs", tech, null, null));

        JsonNode templates = json("GET", "/api/v1/workshop/template-versions/available", wsA, null);
        assertTrue(templates.isArray() && templates.size() > 0, templates.toString());
        JsonNode versionDetail = json("GET",
                "/api/v1/workshop/template-versions/" + templateVersionId, wsA, null);
        assertEquals(templateVersionId, versionDetail.path("versionId").asText());
        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/workshop/template-versions/" + UUID.randomUUID(), wsA, null, null));
    }

    @Test
    void createValidationStatusesAndIdempotency() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");

        Map<String, Object> body = validCreateBody();
        String key = "fx4-create-" + RUN;
        JsonNode created = json("POST", "/api/v1/workshop/jobs", wsA, body, key);
        assertEquals("DRAFT", created.path("status").asText());
        jobIds.add(created.path("id").asText());
        // JC-01: the admin path keeps writing source=ADMIN through the shared creation core.
        assertEquals("ADMIN", jdbc.queryForObject(
                "SELECT source FROM platform_jobs WHERE id = ?", String.class,
                created.path("id").asText()));

        JsonNode replay = json("POST", "/api/v1/workshop/jobs", wsA, body, key);
        assertEquals(created.path("id").asText(), replay.path("id").asText(),
                "idempotent replay returns the same job");

        expectFail("JOB_VALIDATION_FAILED", 422, () -> {
            Map<String, Object> bad = validCreateBody();
            bad.put("vehicleMake", " ");
            raw("POST", "/api/v1/workshop/jobs", wsA, bad, "fx4-badmake-" + RUN);
        });
        expectFail("JOB_VALIDATION_FAILED", 422, () -> {
            Map<String, Object> bad = validCreateBody();
            bad.put("vehicleVin", "SHORT");
            raw("POST", "/api/v1/workshop/jobs", wsA, bad, "fx4-badvin-" + RUN);
        });
        expectFail("TEMPLATE_NOT_FOUND", 404, () -> {
            Map<String, Object> bad = validCreateBody();
            bad.put("templateVersionId", UUID.randomUUID().toString());
            raw("POST", "/api/v1/workshop/jobs", wsA, bad, "fx4-badtpl-" + RUN);
        });

        Map<String, Object> assigned = validCreateBody();
        assigned.put("assignedTechnicianId", techAId);
        JsonNode withTech = json("POST", "/api/v1/workshop/jobs", wsA, assigned, "fx4-asg-" + RUN);
        assertEquals("ASSIGNED", withTech.path("status").asText());
        jobIds.add(withTech.path("id").asText());
        // JC-01 behaviour-identical proof for the admin path: assigned jobs still start INVITED.
        assertEquals("INVITED", jdbc.queryForObject(
                "SELECT assignment_status FROM platform_jobs WHERE id = ?", String.class,
                withTech.path("id").asText()));

        Map<String, Object> scheduled = validCreateBody();
        scheduled.put("scheduledAt", LocalDateTime.now().plusDays(2)
                .format(DateTimeFormatter.ISO_LOCAL_DATE_TIME));
        scheduled.put("durationMinutes", 60);
        JsonNode sched = json("POST", "/api/v1/workshop/jobs", wsA, scheduled, "fx4-sched-" + RUN);
        assertEquals("SCHEDULED", sched.path("status").asText());
        jobIds.add(sched.path("id").asText());
    }

    @Test
    void patchGuardsVersionAndEditableStates() {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-PAT", "DRAFT", null, true);
        int v = versionOf(wsA, jobId);

        JsonNode patched = json("PATCH", "/api/v1/workshop/jobs/" + jobId, wsA,
                Map.of("customerName", "Patched Owner", "version", v));
        assertEquals("Patched Owner", patched.path("customerName").asText());
        assertEquals(v + 1, patched.path("version").asInt());

        expectFail("VERSION_CONFLICT", 409, () -> raw("PATCH",
                "/api/v1/workshop/jobs/" + jobId, wsA,
                Map.of("customerName", "Stale", "version", v), null));

        String published = insertJob("-PUB", "PUBLISHED", techAId, true);
        expectFail("JOB_NOT_EDITABLE", 409, () -> raw("PATCH",
                "/api/v1/workshop/jobs/" + published, wsA,
                Map.of("customerName", "Nope", "version", versionOf(wsA, published)), null));
    }

    @Test
    void assignUnassignLifecycle() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-ASG", "DRAFT", null, true);

        JsonNode assigned = json("POST", "/api/v1/workshop/jobs/" + jobId + "/assign", wsA,
                Map.of("technicianId", techAId, "reason", "fulltest", "version", versionOf(wsA, jobId)));
        assertEquals("ASSIGNED", assigned.path("status").asText());
        assertEquals(techAId, assigned.path("assignedTechnicianId").asText());

        expectFail("JOB_ALREADY_ASSIGNED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/assign", wsA,
                Map.of("technicianId", techAId, "version", versionOf(wsA, jobId)), null));
        expectFail("ASSIGNMENT_INVALID", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/assign", wsA,
                Map.of("technicianId", " ", "version", versionOf(wsA, jobId)), null));

        expectFail("REASON_REQUIRED", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/unassign", wsA,
                Map.of("version", versionOf(wsA, jobId)), null));

        JsonNode unassigned = json("POST", "/api/v1/workshop/jobs/" + jobId + "/unassign", wsA,
                Map.of("reason", "fulltest undo", "version", versionOf(wsA, jobId)));
        assertTrue(unassigned.path("assignedTechnicianId").isNull()
                || unassigned.path("assignedTechnicianId").asText().isEmpty(),
                unassigned.toString());

        expectFail("JOB_NOT_ASSIGNABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/unassign", wsA,
                Map.of("reason", "again", "version", versionOf(wsA, jobId)), null));

        String published = insertJob("-ASN", "PUBLISHED", techAId, true);
        expectFail("JOB_NOT_ASSIGNABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + published + "/assign", wsA,
                Map.of("technicianId", techAId, "version", versionOf(wsA, published)), null));
    }

    @Test
    void rescheduleConsentAndCancelGuards() {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-SCH", "DRAFT", null, true);
        String future = LocalDateTime.now().plusDays(3).format(DateTimeFormatter.ISO_LOCAL_DATE_TIME);
        String past = LocalDateTime.now().minusDays(1).format(DateTimeFormatter.ISO_LOCAL_DATE_TIME);

        expectFail("SCHEDULE_IN_PAST", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reschedule", wsA,
                Map.of("scheduledAt", past, "reason", "probe", "version", versionOf(wsA, jobId)), null));
        expectFail("REASON_REQUIRED", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reschedule", wsA,
                Map.of("scheduledAt", future, "version", versionOf(wsA, jobId)), null));

        JsonNode moved = json("POST", "/api/v1/workshop/jobs/" + jobId + "/reschedule", wsA,
                Map.of("scheduledAt", future, "reason", "fulltest move",
                        "version", versionOf(wsA, jobId), "durationMinutes", 45));
        assertEquals("SCHEDULED", moved.path("status").asText());
        assertTrue(moved.path("scheduledAt").asText().length() > 10,
                moved.path("scheduledAt").asText());

        JsonNode consentOff = json("PUT", "/api/v1/workshop/jobs/" + jobId + "/consent", wsA,
                Map.of("consentGranted", false, "reason", "withdrawn",
                        "version", versionOf(wsA, jobId)));
        assertEquals(false, consentOff.path("consentGranted").asBoolean());
        expectFail("CONSENT_INVALID", 422, () -> raw("PUT",
                "/api/v1/workshop/jobs/" + jobId + "/consent", wsA,
                Map.of("reason", "x", "version", versionOf(wsA, jobId)), null));

        expectFail("CANCEL_REASON_REQUIRED", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/cancel", wsA,
                Map.of("version", versionOf(wsA, jobId)), null));
        JsonNode cancelled = json("POST", "/api/v1/workshop/jobs/" + jobId + "/cancel", wsA,
                Map.of("reason", "fulltest cancel", "version", versionOf(wsA, jobId)));
        assertEquals("CANCELLED", cancelled.path("status").asText());
        expectFail("JOB_ALREADY_CANCELLED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/cancel", wsA,
                Map.of("reason", "again", "version", versionOf(wsA, jobId)), null));
        expectFail("JOB_CONSENT_NOT_EDITABLE", 409, () -> raw("PUT",
                "/api/v1/workshop/jobs/" + jobId + "/consent", wsA,
                Map.of("consentGranted", true, "version", versionOf(wsA, jobId)), null));

        String published = insertJob("-CAN", "PUBLISHED", techAId, true);
        expectFail("JOB_NOT_CANCELLABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + published + "/cancel", wsA,
                Map.of("reason", "probe", "version", versionOf(wsA, published)), null));
        expectFail("JOB_NOT_SCHEDULABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + published + "/reschedule", wsA,
                Map.of("scheduledAt", future, "reason", "probe",
                        "version", versionOf(wsA, published)), null));
    }

    @Test
    void reviewLifecycleGuards() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-REV", "PENDING_REVIEW", techAId, true);

        // Approve with an incomplete checklist (no assessments) → 422.
        expectFail("APPROVAL_CHECKLIST_INCOMPLETE", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/approve", wsA,
                Map.of("version", versionOf(wsA, jobId)), "fx4-approve-" + RUN));

        expectFail("REJECT_REASON_REQUIRED", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reject", wsA,
                Map.of("version", versionOf(wsA, jobId)), null));
        expectFail("REVIEW_COMMENT_INVALID", 422, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reject", wsA,
                Map.of("reason", "needs work", "version", versionOf(wsA, jobId),
                        "itemComments", List.of(Map.of("itemCode", "NOPE-ITEM", "comment", "fix"))),
                null));

        JsonNode rejected = json("POST", "/api/v1/workshop/jobs/" + jobId + "/reject", wsA,
                Map.of("reason", "needs work", "version", versionOf(wsA, jobId)));
        assertEquals("REJECTED", rejected.path("status").asText());

        expectFail("JOB_NOT_PENDING_REVIEW", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/approve", wsA,
                Map.of("version", versionOf(wsA, jobId)), "fx4-approve2-" + RUN));

        JsonNode reopened = json("POST", "/api/v1/workshop/jobs/" + jobId + "/reopen", wsA,
                Map.of("reason", "redo", "version", versionOf(wsA, jobId)));
        assertEquals("IN_PROGRESS", reopened.path("status").asText());

        expectFail("JOB_NOT_APPROVED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/acknowledge", wsA,
                Map.of("reason", "probe", "version", versionOf(wsA, jobId)), null));
        expectFail("ACKNOWLEDGEMENT_REQUIRED", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/close", wsA,
                Map.of("reason", "probe", "version", versionOf(wsA, jobId)), null));
        expectFail("JOB_NOT_REOPENABLE", 409, () -> raw("POST",
                "/api/v1/workshop/jobs/" + jobId + "/reopen", wsA,
                Map.of("reason", "again", "version", versionOf(wsA, jobId)), null));
    }

    @Test
    void assignmentsHistoryAndSubmissionsReads() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        Map<String, Object> body = validCreateBody();
        body.put("assignedTechnicianId", techAId);
        JsonNode created = json("POST", "/api/v1/workshop/jobs", wsA, body, "fx4-hist-" + RUN);
        String jobId = created.path("id").asText();
        jobIds.add(jobId);

        JsonNode assignments = json("GET", "/api/v1/workshop/jobs/" + jobId + "/assignments", wsA, null);
        assertTrue(assignments.isArray() && assignments.size() >= 1, assignments.toString());
        assertTrue(assignments.toString().contains(techAId), assignments.toString());

        JsonNode history = json("GET", "/api/v1/workshop/jobs/" + jobId + "/history", wsA, null);
        assertTrue(history.isArray() && history.size() >= 1, history.toString());
        assertTrue(history.toString().contains("Job created"), history.toString());

        JsonNode submissions = json("GET", "/api/v1/workshop/jobs/" + jobId + "/submissions", wsA, null);
        assertTrue(submissions.isArray(), submissions.toString());

        JsonNode review = json("GET", "/api/v1/workshop/jobs/" + jobId + "/review", wsA, null);
        assertNotNull(review);
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    for (String table : List.of(
                            "platform_job_assignments", "platform_job_status_history",
                            "platform_job_approvals", "platform_review_comments",
                            "platform_notifications")) {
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
                jdbc.update("DELETE FROM account_idempotency_keys WHERE actor_user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized LIKE ?)", "%" + RUN + "%");
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
