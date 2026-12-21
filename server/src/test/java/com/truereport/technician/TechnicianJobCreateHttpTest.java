package com.truereport.technician;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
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
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * JC-02: POST /api/v1/technician/jobs HTTP contract. Technician creates a
 * self-assigned ACCEPTED job (source TECHNICIAN in the DB), spoofed assignee
 * 400, missing consent 422, idempotent replay, cross-branch template 404,
 * role matcher 403 for workshop admin/platform, and ORG-scope technician 403
 * (the active branch comes from the session only, never the body).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TechnicianJobCreateHttpTest {

    private static final String TECH = "tech.a@truereport.test";
    private static final String ADMIN = "admin.a@truereport.test";
    private static final String PLATFORM = "platform@truereport.test";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private RestClient client;
    private final List<String> jobIds = new ArrayList<>();
    private final Map<String, Boolean> selfServiceOriginals = new LinkedHashMap<>();
    private String seededTemplateId;
    private String seededTemplateVersionId;

    // JC-04: captured before the first mutation so the shared dev seed is restored.
    private boolean branchToggleCaptured;
    private boolean branchToggleOriginal;
    private boolean membershipOverrideCaptured;
    private Boolean membershipOverrideOriginal;

    private RestClient client() {
        if (client == null) {
            client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        }
        return client;
    }

    @AfterEach
    void cleanUp() {
        if (branchToggleCaptured) {
            jdbc.update("UPDATE workshops SET technician_create_jobs = ? WHERE name = 'Workshop A'",
                    branchToggleOriginal);
        }
        if (membershipOverrideCaptured) {
            if (membershipOverrideOriginal == null) {
                jdbc.update("UPDATE workshop_memberships SET can_create_jobs = NULL"
                                + " WHERE workshop_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', ''))",
                        workshopUuid("Workshop A"), userId(TECH));
            } else {
                jdbc.update("UPDATE workshop_memberships SET can_create_jobs = ?"
                                + " WHERE workshop_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', ''))",
                        membershipOverrideOriginal, workshopUuid("Workshop A"), userId(TECH));
            }
        }
        for (Map.Entry<String, Boolean> entry : selfServiceOriginals.entrySet()) {
            jdbc.update("UPDATE platform_template_versions SET self_service_enabled = ? WHERE id = ?",
                    entry.getValue(), entry.getKey());
        }
        selfServiceOriginals.clear();
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    for (String table : List.of(
                            "platform_job_assignments", "platform_job_status_history")) {
                        jdbc.update("DELETE FROM " + table + " WHERE job_id = ?", jobId);
                    }
                    jdbc.update("DELETE FROM platform_notifications WHERE payload_json LIKE ?",
                            "%" + jobId + "%");
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
                if (seededTemplateVersionId != null) {
                    jdbc.update("DELETE FROM platform_template_versions WHERE id = ?",
                            seededTemplateVersionId);
                }
                if (seededTemplateId != null) {
                    jdbc.update("DELETE FROM platform_templates WHERE id = ?", seededTemplateId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }

    // ------------------------------------------------------------ harness

    private JsonNode read(String body) {
        try {
            return body == null || body.isBlank() ? null : objectMapper.readTree(body);
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body,
                                       String idempotencyKey) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        if (idempotencyKey != null) {
            req.header("Idempotency-Key", idempotencyKey);
        }
        var spec = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return spec.retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, String token, Object body, String idempotencyKey) {
        return read(raw("POST", path, token, body, idempotencyKey).getBody());
    }

    private JsonNode put(String path, String token, Object body) {
        return read(raw("PUT", path, token, body, null).getBody());
    }

    private JsonNode get(String path, String token) {
        return read(raw("GET", path, token, null, null).getBody());
    }

    /**
     * JC-03: flips the self-service opt-in and remembers the original value so
     * the shared dev seed is restored after the test.
     */
    private void setSelfService(String versionId, boolean enabled) {
        selfServiceOriginals.computeIfAbsent(versionId, id -> Boolean.TRUE.equals(
                jdbc.queryForObject(
                        "SELECT self_service_enabled FROM platform_template_versions WHERE id = ?",
                        Boolean.class, id)));
        jdbc.update("UPDATE platform_template_versions SET self_service_enabled = ? WHERE id = ?",
                enabled, versionId);
    }

    /** JC-04: flips the branch switch and remembers the original value. */
    private void setBranchCreateJobs(boolean enabled) {
        if (!branchToggleCaptured) {
            branchToggleOriginal = Boolean.TRUE.equals(jdbc.queryForObject(
                    "SELECT technician_create_jobs FROM workshops WHERE name = 'Workshop A'",
                    Boolean.class));
            branchToggleCaptured = true;
        }
        jdbc.update("UPDATE workshops SET technician_create_jobs = ? WHERE name = 'Workshop A'",
                enabled);
    }

    /** JC-04: sets the technician's override (null = inherit) and remembers the original. */
    private void setTechnicianOverride(Boolean value) {
        if (!membershipOverrideCaptured) {
            membershipOverrideOriginal = jdbc.queryForObject(
                    "SELECT can_create_jobs FROM workshop_memberships"
                            + " WHERE workshop_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', ''))",
                    Boolean.class, workshopUuid("Workshop A"), userId(TECH));
            membershipOverrideCaptured = true;
        }
        if (value == null) {
            jdbc.update("UPDATE workshop_memberships SET can_create_jobs = NULL"
                            + " WHERE workshop_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', ''))",
                    workshopUuid("Workshop A"), userId(TECH));
        } else {
            jdbc.update("UPDATE workshop_memberships SET can_create_jobs = ?"
                            + " WHERE workshop_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', ''))",
                    value, workshopUuid("Workshop A"), userId(TECH));
        }
    }

    private JsonNode staffEntry(JsonNode roster, String technicianId) {
        for (JsonNode entry : roster) {
            if (technicianId.equals(entry.get("userId").asText())) {
                return entry;
            }
        }
        return null;
    }

    private JsonNode selfServiceEntry(JsonNode list, String versionId) {
        if (list == null) {
            return null;
        }
        for (JsonNode entry : list) {
            if (versionId.equals(entry.get("versionId").asText())) {
                return entry;
            }
        }
        return null;
    }

    private String login(String email) {
        JsonNode response = post("/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()), null);
        return response.get("accessToken").asText();
    }

    private JsonNode expectCreated(String path, String token, Object body,
                                   String idempotencyKey) {
        ResponseEntity<String> response = raw("POST", path, token, body, idempotencyKey);
        assertEquals(201, response.getStatusCode().value(), response.getBody());
        return read(response.getBody());
    }

    private JsonNode expectError(int status, String code, String path, String token,
                                 Object body) {
        return expectError("POST", status, code, path, token, body);
    }

    private JsonNode expectError(String method, int status, String code, String path,
                                 String token, Object body) {
        try {
            ResponseEntity<String> response = raw(method, path, token, body, null);
            fail("expected " + status + " " + code + " but got "
                    + response.getStatusCode().value() + " " + response.getBody());
            return null;
        } catch (HttpClientErrorException exception) {
            assertEquals(status, exception.getStatusCode().value(),
                    exception.getResponseBodyAsString());
            assertTrue(exception.getResponseBodyAsString().contains(code),
                    exception.getResponseBodyAsString());
            return read(exception.getResponseBodyAsString());
        }
    }

    // -------------------------------------------------------------- data

    private static UUID toUuid(Object value) {
        if (value instanceof byte[] bytes) {
            ByteBuffer buffer = ByteBuffer.wrap(bytes);
            return new UUID(buffer.getLong(), buffer.getLong());
        }
        return UUID.fromString(String.valueOf(value));
    }

    private String userId(String email) {
        Object id = jdbc.queryForObject(
                "SELECT id FROM users WHERE email_normalized = ?", Object.class, email);
        return toUuid(id).toString();
    }

    private String workshopUuid(String name) {
        Object id = jdbc.queryForObject("SELECT id FROM workshops WHERE name = ?",
                Object.class, name);
        return toUuid(id).toString();
    }

    private String workshopOrgUuid(String name) {
        Object id = jdbc.queryForObject("SELECT organisation_id FROM workshops WHERE name = ?",
                Object.class, name);
        return toUuid(id).toString();
    }

    /** A published template visible to Workshop A, resolved through the real admin API. */
    private String availableTemplateVersion(String adminToken) {
        JsonNode templates = read(raw("GET", "/api/v1/workshop/template-versions/available",
                adminToken, null, null).getBody());
        assertTrue(templates != null && templates.size() > 0, "no available template seeded");
        return templates.get(0).get("versionId").asText();
    }

    /** A published WORKSHOP-scoped template owned by Workshop B. */
    private String workshopBTemplateVersion() {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        seededTemplateId = UUID.randomUUID().toString();
        seededTemplateVersionId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_templates
                    (id, code, name, status, scope, workshop_id, created_at, updated_at)
                VALUES (?, ?, ?, 'ACTIVE', 'WORKSHOP', ?, UTC_TIMESTAMP(), UTC_TIMESTAMP())
                """, seededTemplateId, "QA-JC02-B-" + suffix, "QA JC-02 Branch B",
                workshopUuid("Workshop B"));
        jdbc.update("""
                INSERT INTO platform_template_versions
                    (id, template_id, version_no, status, self_service_enabled,
                     created_at, updated_at)
                VALUES (?, ?, 1, 'PUBLISHED', TRUE, UTC_TIMESTAMP(), UTC_TIMESTAMP())
                """, seededTemplateVersionId, seededTemplateId);
        return seededTemplateVersionId;
    }

    private static String uniqueVin() {
        return ("JT2" + UUID.randomUUID().toString().replace("-", ""))
                .toUpperCase(Locale.ROOT).substring(0, 17);
    }

    private Map<String, Object> validBody(String templateVersionId) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("templateVersionId", templateVersionId);
        body.put("customerName", "JC-02 Customer");
        body.put("customerPhone", "+971500000020");
        body.put("customerEmail", "jc02@truereport.test");
        body.put("vehicleVin", uniqueVin());
        body.put("vehicleMake", "Toyota");
        body.put("vehicleModel", "Corolla");
        body.put("vehicleYear", 2022);
        body.put("vehiclePlate", "JC02" + UUID.randomUUID().toString()
                .replace("-", "").substring(0, 6).toUpperCase(Locale.ROOT));
        body.put("odometerValue", 15000);
        body.put("odometerUnit", "KM");
        body.put("transmission", "AUTOMATIC");
        body.put("fuelType", "PETROL");
        body.put("preferredLanguage", "en");
        body.put("consentGranted", true);
        return body;
    }

    // ------------------------------------------------------------- tests

    @Test
    void technicianCreatesSelfAssignedAcceptedJob() {
        String techToken = login(TECH);
        String adminToken = login(ADMIN);
        String technicianId = userId(TECH);
        String templateVersionId = availableTemplateVersion(adminToken);
        setSelfService(templateVersionId, true);

        JsonNode created = expectCreated("/api/v1/technician/jobs", techToken,
                validBody(templateVersionId), null);
        String jobId = created.get("id").asText();
        jobIds.add(jobId);

        assertTrue(created.get("reference").asText().startsWith("JOB-"),
                created.get("reference").asText());
        assertEquals("ASSIGNED", created.get("status").asText(), created.toString());
        assertEquals("ACCEPTED", created.get("assignmentStatus").asText(), created.toString());
        assertEquals(technicianId, created.get("assignedTechnicianId").asText());

        Map<String, Object> row = jdbc.queryForMap("""
                SELECT source, assignment_status, assigned_technician_id, created_by, status
                FROM platform_jobs WHERE id = ?
                """, jobId);
        assertEquals("TECHNICIAN", row.get("source"));
        assertEquals("ACCEPTED", row.get("assignment_status"));
        assertEquals(technicianId, row.get("assigned_technician_id"));
        assertEquals(technicianId, row.get("created_by"));
        assertEquals("ASSIGNED", row.get("status"));
        assertEquals("ACCEPTED", jdbc.queryForObject("""
                SELECT status FROM platform_job_assignments
                WHERE job_id = ? AND unassigned_at IS NULL
                """, String.class, jobId));
        assertNotNull(jdbc.queryForObject(
                "SELECT id FROM platform_job_status_history WHERE job_id = ? LIMIT 1",
                String.class, jobId));
    }

    @Test
    void explicitStartIsServerSideAndIdempotent() {
        String techToken = login(TECH);
        String adminToken = login(ADMIN);
        String templateVersionId = availableTemplateVersion(adminToken);
        setSelfService(templateVersionId, true);

        JsonNode created = expectCreated("/api/v1/technician/jobs", techToken,
                validBody(templateVersionId), null);
        String jobId = created.get("id").asText();
        jobIds.add(jobId);
        assertEquals("ASSIGNED", created.get("status").asText());
        assertEquals("TECHNICIAN", created.get("source").asText());

        JsonNode started = post("/api/v1/technician/jobs/" + jobId + "/start",
                techToken, null, null);
        assertEquals("IN_PROGRESS", started.get("status").asText(), started.toString());
        assertFalse(started.get("startedAt").isNull(), started.toString());
        int versionAfterStart = started.get("version").asInt();

        JsonNode again = post("/api/v1/technician/jobs/" + jobId + "/start",
                techToken, null, null);
        assertEquals(versionAfterStart, again.get("version").asInt(),
                "a second start is a no-op");
        assertEquals("IN_PROGRESS", again.get("status").asText());
    }

    // ---------------------------------------- JC-07 admin visibility

    /** Recipients of every notification referencing [jobId]. */
    private Set<String> notificationRecipients(String jobId) {
        return new HashSet<>(jdbc.queryForList(
                "SELECT user_id FROM platform_notifications WHERE payload_json LIKE ?",
                String.class, "%" + jobId + "%"));
    }

    private Set<String> activeBranchAdminIds(String workshopName) {
        Set<String> ids = new HashSet<>();
        for (Object id : jdbc.queryForList(
                "SELECT user_id FROM workshop_memberships"
                        + " WHERE workshop_id = UNHEX(REPLACE(?, '-', ''))"
                        + " AND member_role = 'WORKSHOP_ADMIN' AND status = 'ACTIVE'",
                Object.class, workshopUuid(workshopName))) {
            ids.add(toUuid(id).toString());
        }
        return ids;
    }

    @Test
    void technicianCreatedJobNotifiesBranchAdminsOnly() {
        String techToken = login(TECH);
        String adminToken = login(ADMIN);
        String technicianId = userId(TECH);
        String otherBranchAdminId = userId("admin.b@truereport.test");
        String templateVersionId = availableTemplateVersion(adminToken);
        setSelfService(templateVersionId, true);

        // An org owner/admin who is NOT a branch admin of Workshop A.
        String orgId = workshopOrgUuid("Workshop A");
        String orgMembershipId = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO organisation_memberships
                    (id, organisation_id, user_id, org_role, status, is_primary,
                     created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        'ORG_OWNER', 'ACTIVE', FALSE, UTC_TIMESTAMP(), UTC_TIMESTAMP(), 0)
                """, orgMembershipId, orgId, otherBranchAdminId);
        try {
            JsonNode created = expectCreated("/api/v1/technician/jobs", techToken,
                    validBody(templateVersionId), null);
            String jobId = created.get("id").asText();
            jobIds.add(jobId);

            Set<String> recipients = notificationRecipients(jobId);
            Set<String> branchAdmins = activeBranchAdminIds("Workshop A");
            branchAdmins.remove(technicianId);

            assertEquals(branchAdmins, recipients);
            assertFalse(recipients.contains(technicianId),
                    "the creating technician must not be notified");
            assertFalse(recipients.contains(otherBranchAdminId),
                    "an org owner without a branch membership must not be notified");
            assertEquals(recipients.size(), jdbc.queryForObject(
                    "SELECT COUNT(*) FROM platform_notifications"
                            + " WHERE type = 'JOB_CREATED_BY_TECHNICIAN' AND payload_json LIKE ?",
                    Integer.class, "%" + jobId + "%"));
        } finally {
            jdbc.update("DELETE FROM organisation_memberships WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    orgMembershipId);
        }
    }

    @Test
    void adminCreatedJobKeepsItsExistingNotifications() {
        String adminToken = login(ADMIN);
        String technicianId = userId(TECH);
        String templateVersionId = availableTemplateVersion(adminToken);
        Map<String, Object> body = validBody(templateVersionId);
        body.put("assignedTechnicianId", technicianId);

        JsonNode created = expectCreated("/api/v1/workshop/jobs", adminToken, body, null);
        String jobId = created.get("id").asText();
        jobIds.add(jobId);

        assertEquals("ADMIN", created.get("source").asText(), created.toString());
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_notifications"
                        + " WHERE type = 'JOB_CREATED_BY_TECHNICIAN' AND payload_json LIKE ?",
                Integer.class, "%" + jobId + "%"));
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_notifications"
                        + " WHERE type = 'JOB_ASSIGNED' AND payload_json LIKE ?",
                Integer.class, "%" + jobId + "%"));
    }

    @Test
    void workshopJobDtosExposeSourceAndCreatorAdditively() {
        String techToken = login(TECH);
        String adminToken = login(ADMIN);
        String technicianId = userId(TECH);
        String templateVersionId = availableTemplateVersion(adminToken);
        setSelfService(templateVersionId, true);

        JsonNode created = expectCreated("/api/v1/technician/jobs", techToken,
                validBody(templateVersionId), null);
        String jobId = created.get("id").asText();
        jobIds.add(jobId);

        JsonNode record = get("/api/v1/workshop/jobs/" + jobId, adminToken);
        assertEquals("TECHNICIAN", record.get("source").asText(), record.toString());
        assertEquals("Technician A", record.get("createdByName").asText(), record.toString());
        assertEquals(technicianId, record.get("assignedTechnicianId").asText());

        JsonNode page = get("/api/v1/workshop/jobs?search="
                + created.get("reference").asText(), adminToken);
        JsonNode item = null;
        for (JsonNode entry : page.get("items")) {
            if (jobId.equals(entry.get("id").asText())) {
                item = entry;
            }
        }
        assertNotNull(item, "technician-created job missing from the workshop list");
        assertEquals("TECHNICIAN", item.get("source").asText(), item.toString());
        assertEquals("Technician A", item.get("createdByName").asText(), item.toString());
    }

    @Test
    void spoofedAssigneeIsRejected() {
        String techToken = login(TECH);
        String templateVersionId = availableTemplateVersion(login(ADMIN));
        setSelfService(templateVersionId, true);
        Map<String, Object> body = validBody(templateVersionId);
        body.put("assignedTechnicianId", UUID.randomUUID().toString());
        expectError(400, "ASSIGNEE_FORCED", "/api/v1/technician/jobs", techToken, body);
    }

    @Test
    void missingConsentIsRejected() {
        String techToken = login(TECH);
        Map<String, Object> body = validBody(availableTemplateVersion(login(ADMIN)));
        body.put("consentGranted", false);
        JsonNode error = expectError(422, "JOB_VALIDATION_FAILED", "/api/v1/technician/jobs",
                techToken, body);
        assertTrue(error.toString().contains("consentGranted"), error.toString());
    }

    @Test
    void workshopAdminAndPlatformTokensAreRejected() {
        String adminToken = login(ADMIN);
        Object body = validBody(availableTemplateVersion(adminToken));
        expectError(403, "FORBIDDEN", "/api/v1/technician/jobs", adminToken, body);
        expectError(403, "FORBIDDEN", "/api/v1/technician/jobs", login(PLATFORM), body);
    }

    @Test
    void templateOfAnotherBranchIsNotFound() {
        String techToken = login(TECH);
        expectError(404, "TEMPLATE_NOT_FOUND", "/api/v1/technician/jobs", techToken,
                validBody(workshopBTemplateVersion()));
    }

    @Test
    void orgScopeTechnicianTokenIsRejected() {
        // DEC-02: a technician can no longer select an organisation, so the
        // ORG-scope token comes from a management login instead.
        String adminToken = login(ADMIN);
        String templateVersionId = availableTemplateVersion(adminToken);
        JsonNode selected = post("/api/v1/auth/select-organisation", adminToken,
                Map.of("organisationId", workshopOrgUuid("Workshop A")), null);
        String orgToken = selected.get("accessToken").asText();
        assertFalse(orgToken.isBlank());
        expectError(403, "FORBIDDEN", "/api/v1/technician/jobs", orgToken,
                validBody(templateVersionId));
    }

    @Test
    void idempotencyKeyReplaysTheSameJob() {
        String techToken = login(TECH);
        String templateVersionId = availableTemplateVersion(login(ADMIN));
        setSelfService(templateVersionId, true);
        String key = "jc02-" + UUID.randomUUID();

        JsonNode first = expectCreated("/api/v1/technician/jobs", techToken,
                validBody(templateVersionId), key);
        jobIds.add(first.get("id").asText());
        JsonNode replay = expectCreated("/api/v1/technician/jobs", techToken,
                validBody(templateVersionId), key);

        assertEquals(first.get("id").asText(), replay.get("id").asText());
        assertEquals(first.get("reference").asText(), replay.get("reference").asText());
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_jobs WHERE reference = ?", Integer.class,
                first.get("reference").asText()));
    }

    // --------------------------------------------------- JC-03 self-service

    @Test
    void availableTemplatesListSelfServiceBranchTemplatesWithDetail() {
        String techToken = login(TECH);
        String versionId = availableTemplateVersion(login(ADMIN));
        setSelfService(versionId, true);

        JsonNode entry = selfServiceEntry(
                get("/api/v1/technician/template-versions/available", techToken), versionId);
        assertNotNull(entry, "self-service template missing from the technician list");
        assertTrue(entry.get("itemCount").asInt() > 0, entry.toString());
        assertEquals(entry.get("itemCount").asInt(), entry.get("items").size());
        assertTrue(entry.get("items").get(0).has("stableCode"), entry.toString());
        assertTrue(entry.get("items").get(0).has("categoryId"), entry.toString());

        setSelfService(versionId, false);
        assertNull(selfServiceEntry(
                get("/api/v1/technician/template-versions/available", techToken), versionId));
    }

    @Test
    void availableTemplatesNeverLeakAnotherBranchesTemplate() {
        String techToken = login(TECH);
        // Published, self-service enabled, but owned by Workshop B.
        String otherBranchVersion = workshopBTemplateVersion();
        assertNull(selfServiceEntry(
                get("/api/v1/technician/template-versions/available", techToken),
                otherBranchVersion));
    }

    @Test
    void availableTemplatesRequireTheTechnicianRole() {
        expectError("GET", 403, "FORBIDDEN", "/api/v1/technician/template-versions/available",
                login(ADMIN), null);
    }

    @Test
    void createWithNonSelfServiceTemplateIsRejected() {
        String techToken = login(TECH);
        String versionId = availableTemplateVersion(login(ADMIN));
        setSelfService(versionId, false);
        expectError(422, "TEMPLATE_NOT_SELF_SERVICE", "/api/v1/technician/jobs", techToken,
                validBody(versionId));
    }

    @Test
    void platformAdminTogglesTheSelfServiceOptIn() {
        String platformToken = login(PLATFORM);
        String versionId = availableTemplateVersion(login(ADMIN));
        String templateId = jdbc.queryForObject(
                "SELECT template_id FROM platform_template_versions WHERE id = ?",
                String.class, versionId);
        setSelfService(versionId, false);

        String path = "/api/v1/platform/master/templates/" + templateId
                + "/versions/" + versionId + "/self-service";
        JsonNode enabled = put(path, platformToken, Map.of("enabled", true));
        assertTrue(enabled.get("selfServiceEnabled").asBoolean(), enabled.toString());
        assertEquals(Boolean.TRUE, jdbc.queryForObject(
                "SELECT self_service_enabled FROM platform_template_versions WHERE id = ?",
                Boolean.class, versionId));
        assertFalse(put(path, platformToken, Map.of("enabled", false))
                .get("selfServiceEnabled").asBoolean());

        // Only platform admins may change the opt-in.
        expectError("PUT", 403, "FORBIDDEN", path, login(ADMIN), Map.of("enabled", true));
    }

    // --------------------------------------------------- JC-04 creation toggles

    @Test
    void branchSwitchOffBlocksCreateAndAvailableList() {
        String techToken = login(TECH);
        String versionId = availableTemplateVersion(login(ADMIN));
        setSelfService(versionId, true);
        setBranchCreateJobs(false);

        expectError(403, "JOB_CREATE_DISABLED", "/api/v1/technician/jobs", techToken,
                validBody(versionId));
        expectError("GET", 403, "JOB_CREATE_DISABLED",
                "/api/v1/technician/template-versions/available", techToken, null);
    }

    @Test
    void perTechnicianOverrideFalseBlocksEvenWhenBranchAllows() {
        String techToken = login(TECH);
        String versionId = availableTemplateVersion(login(ADMIN));
        setSelfService(versionId, true);
        setBranchCreateJobs(true);
        setTechnicianOverride(false);

        expectError(403, "JOB_CREATE_DISABLED", "/api/v1/technician/jobs", techToken,
                validBody(versionId));
        expectError("GET", 403, "JOB_CREATE_DISABLED",
                "/api/v1/technician/template-versions/available", techToken, null);
    }

    @Test
    void perTechnicianOverrideTrueWinsOverBranchOff() {
        String techToken = login(TECH);
        String versionId = availableTemplateVersion(login(ADMIN));
        setSelfService(versionId, true);
        setBranchCreateJobs(false);
        setTechnicianOverride(true);

        JsonNode created = expectCreated("/api/v1/technician/jobs", techToken,
                validBody(versionId), null);
        jobIds.add(created.get("id").asText());
        assertNotNull(get("/api/v1/technician/template-versions/available", techToken));
    }

    @Test
    void nullOverrideInheritsTheBranchSwitch() {
        String techToken = login(TECH);
        String versionId = availableTemplateVersion(login(ADMIN));
        setSelfService(versionId, true);
        setTechnicianOverride(null);

        setBranchCreateJobs(false);
        expectError(403, "JOB_CREATE_DISABLED", "/api/v1/technician/jobs", techToken,
                validBody(versionId));

        setBranchCreateJobs(true);
        JsonNode created = expectCreated("/api/v1/technician/jobs", techToken,
                validBody(versionId), null);
        jobIds.add(created.get("id").asText());
    }

    @Test
    void workshopAdminUpdatesTheBranchCreationSwitch() {
        String adminToken = login(ADMIN);
        setBranchCreateJobs(true);
        assertTrue(get("/api/v1/workshop/settings", adminToken)
                .get("technicianCreateJobs").asBoolean());

        JsonNode off = put("/api/v1/workshop/settings", adminToken,
                Map.of("technicianCreateJobs", false));
        assertFalse(off.get("technicianCreateJobs").asBoolean());
        assertEquals(Boolean.FALSE, jdbc.queryForObject(
                "SELECT technician_create_jobs FROM workshops WHERE name = 'Workshop A'",
                Boolean.class));

        // Only workshop admins may read or change the branch switch.
        expectError("GET", 403, "FORBIDDEN", "/api/v1/workshop/settings", login(TECH), null);
        expectError("PUT", 403, "FORBIDDEN", "/api/v1/workshop/settings", login(TECH),
                Map.of("technicianCreateJobs", true));
    }

    @Test
    void workshopAdminUpdatesTheTechnicianCreationOverride() {
        String adminToken = login(ADMIN);
        String technicianId = userId(TECH);
        String path = "/api/v1/workshop/technicians/" + technicianId + "/create-jobs";
        setTechnicianOverride(null);

        JsonNode off = put(path, adminToken, Map.of("canCreateJobs", false));
        assertFalse(off.get("canCreateJobs").asBoolean());
        JsonNode roster = staffEntry(get("/api/v1/workshop/staff", adminToken), technicianId);
        assertNotNull(roster);
        assertFalse(roster.get("canCreateJobs").asBoolean());

        JsonNode cleared = put(path, adminToken,
                java.util.Collections.singletonMap("canCreateJobs", null));
        // Jackson omits null fields, so the cleared override may be absent.
        assertTrue(cleared.get("canCreateJobs") == null
                || cleared.get("canCreateJobs").isNull());
        assertNull(jdbc.queryForObject(
                "SELECT can_create_jobs FROM workshop_memberships"
                        + " WHERE workshop_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', ''))",
                Boolean.class, workshopUuid("Workshop A"), technicianId));

        // Technicians cannot change their own override.
        expectError("PUT", 403, "FORBIDDEN", path, login(TECH),
                Map.of("canCreateJobs", true));
    }
}
