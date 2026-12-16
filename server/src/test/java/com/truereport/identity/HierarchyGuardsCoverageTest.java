package com.truereport.identity;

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
 * FULLTEST F2 mutation kills (identity): HierarchyService branches that
 * survived PIT — hierarchy search/filter matching (branch name, account
 * match, empty-list exclusion), platform-admin create idempotent replay,
 * platform password-reset happy path + replay + session revocation,
 * technician weak-password refusal, disable-platform-admin return, and
 * technician disable releasing open assignments.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class HierarchyGuardsCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PW = "HierFx4#Admin2026";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> createdUserIds = new ArrayList<>();
    private final List<String> createdWorkshopIds = new ArrayList<>();
    private final List<String> createdJobIds = new ArrayList<>();
    private String workshopAId;
    private String workshopBId;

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

    private JsonNode json(String method, String path, String token, Object body, String idem) {
        return read(raw(method, path, token, body, idem).getBody());
    }

    private JsonNode json(String method, String path, String token, Object body) {
        return json(method, path, token, body, null);
    }

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()), null)
                .get("accessToken").asText();
    }

    private void expectStatus(String code, int status, Runnable action) {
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

    private void setupWorkshops() {
        if (workshopAId != null) {
            return;
        }
        for (var row : jdbc.queryForList("SELECT id, name FROM workshops")) {
            Object rawId = row.get("id");
            String id = rawId instanceof byte[] bytes ? bytesToUuid(bytes) : String.valueOf(rawId);
            if ("Workshop A".equals(row.get("name"))) {
                workshopAId = id;
            }
            if ("Workshop B".equals(row.get("name"))) {
                workshopBId = id;
            }
        }
    }

    private String email(String tag) {
        return "qa.hierfx4" + tag + "." + RUN + "@truereport.test";
    }

    private JsonNode createWorkshopAdmin(String platTok, String tag) {
        JsonNode created = json("POST", "/api/v1/platform/users", platTok, Map.of(
                "email", email(tag),
                "displayName", "HierFx4 Admin " + tag,
                "temporaryPassword", PW,
                "role", "WORKSHOP_ADMIN",
                "workshopId", workshopBId), "hierfx4-wa-" + tag + "-" + RUN);
        createdUserIds.add(created.get("userId").asText());
        return created;
    }

    private JsonNode createTechnician(String wsTok, String tag) {
        JsonNode created = json("POST", "/api/v1/workshop/technicians", wsTok, Map.of(
                "email", email(tag),
                "displayName", "HierFx4 Tech " + tag,
                "initialPassword", PW), "hierfx4-tech-" + tag + "-" + RUN);
        createdUserIds.add(created.get("userId").asText());
        return created;
    }

    private boolean loginWorks(String email, String password) {
        try {
            json("POST", "/api/v1/auth/login", null,
                    Map.of("email", email, "password", password), null);
            return true;
        } catch (HttpClientErrorException e) {
            return false;
        }
    }

    @Test
    void hierarchySearchBranchesAndEmptyFilterExclusion() {
        setupWorkshops();
        String plat = tokenOf("platform@truereport.test");

        // Fresh workshop with no accounts: filtered views must exclude it.
        JsonNode workshop = json("POST", "/api/v1/platform/workshops", plat, Map.of(
                "name", "FX4 Empty " + RUN, "branchName", "Fx4Branch" + RUN), null);
        String emptyId = workshop.path("id").asText();
        createdWorkshopIds.add(emptyId);

        JsonNode byBranch = json("GET",
                "/api/v1/platform/hierarchy?search=Fx4Branch" + RUN, plat, null);
        assertTrue(byBranch.toString().contains("FX4 Empty " + RUN),
                "branch-name search matches: " + byBranch.toString());

        JsonNode filtered = json("GET",
                "/api/v1/platform/hierarchy?status=DISABLED&search=FX4 Empty " + RUN.replace(" ", "%20"),
                plat, null);
        assertTrue(!filtered.toString().contains("FX4 Empty " + RUN),
                "workshop with no disabled accounts is filtered out");

        JsonNode noMatch = json("GET", "/api/v1/platform/hierarchy?search=fx4-gibberish-" + RUN,
                plat, null);
        assertEquals(0, noMatch.path("workshops").size(), noMatch.toString());
        assertEquals(0, noMatch.path("totalAccounts").asInt());
    }

    @Test
    void platformAdminCreateReplayAndDisable() {
        String plat = tokenOf("platform@truereport.test");
        Map<String, Object> body = Map.of(
                "email", email("padmin"),
                "displayName", "Fx4 Second Admin",
                "temporaryPassword", PW);
        JsonNode created = json("POST", "/api/v1/platform/admins", plat, body,
                "hierfx4-padmin-" + RUN);
        String userId = created.path("userId").asText();
        createdUserIds.add(userId);
        assertEquals("PLATFORM_OWNER", created.path("role").asText());
        assertEquals("OWNER", created.path("platformRole").asText());

        JsonNode replay = json("POST", "/api/v1/platform/admins", plat, body,
                "hierfx4-padmin-" + RUN);
        assertEquals(userId, replay.path("userId").asText(), "idempotent replay returns same admin");

        expectStatus("EMAIL_EXISTS", 409,
                () -> raw("POST", "/api/v1/platform/admins", plat, body, null));

        JsonNode disabled = json("PATCH", "/api/v1/platform/admins/" + userId + "/disable",
                plat, Map.of("reason", "fx4 probe"), null);
        assertEquals("DISABLED", disabled.path("status").asText(), disabled.toString());
        assertTrue(!loginWorks(email("padmin"), PW), "disabled platform admin cannot log in");
    }

    @Test
    void platformPasswordResetHappyPathReplayAndRevocation() {
        setupWorkshops();
        String plat = tokenOf("platform@truereport.test");
        JsonNode admin = createWorkshopAdmin(plat, "reset");
        String userId = admin.get("userId").asText();
        String oldToken = json("POST", "/api/v1/auth/login", null,
                Map.of("email", email("reset"), "password", PW), null)
                .get("accessToken").asText();

        String newPassword = "ResetFx4#2026!";
        String key = "hierfx4-reset-" + RUN;
        JsonNode reset = json("POST", "/api/v1/platform/users/" + userId + "/password-reset",
                plat, Map.of("newPassword", newPassword), key);
        assertEquals(userId, reset.path("userId").asText());

        JsonNode replay = json("POST", "/api/v1/platform/users/" + userId + "/password-reset",
                plat, Map.of("newPassword", newPassword), key);
        assertEquals(userId, replay.path("userId").asText(), "reset replay returns stored state");

        assertTrue(loginWorks(email("reset"), newPassword), "new password logs in");
        assertTrue(!loginWorks(email("reset"), PW), "old password no longer logs in");
        expectStatus("AUTH_SESSION_INACTIVE", 401,
                () -> raw("GET", "/api/v1/workshop/staff", oldToken, null, null));
    }

    @Test
    void technicianWeakPasswordAndAuditTrail() {
        setupWorkshops();
        String wsA = tokenOf("admin.a@truereport.test");
        expectStatus("PASSWORD_POLICY_VIOLATION", 422, () -> raw("POST",
                "/api/v1/workshop/technicians", wsA, Map.of(
                        "email", email("weak"),
                        "displayName", "Weak Tech",
                        "initialPassword", "abcdefghijkl"), "hierfx4-weak-" + RUN));

        JsonNode tech = createTechnician(wsA, "audit");
        String techId = tech.get("userId").asText();
        Integer audits = jdbc.queryForObject("""
                SELECT COUNT(*) FROM audit_events
                WHERE actor_user_id IS NOT NULL AND action = 'ACCOUNT_CREATED'
                  AND entity_id = UNHEX(REPLACE(?, '-', ''))
                """, Integer.class, techId);
        assertTrue(audits != null && audits >= 1,
                "ACCOUNT_CREATED audit written for technician (was " + audits + ")");
        assertTrue(loginWorks(email("audit"), PW), "new technician can log in (ACTIVE)");
    }

    @Test
    void disablingTechnicianReleasesOpenAssignments() {
        setupWorkshops();
        String plat = tokenOf("platform@truereport.test");
        String wsA = tokenOf("admin.a@truereport.test");
        JsonNode tech = createTechnician(wsA, "release");
        String techId = tech.get("userId").asText();

        JsonNode tpl = json("GET", "/api/v1/workshop/template-versions/available", wsA, null);
        Map<String, Object> jobBody = new HashMap<>();
        jobBody.put("templateVersionId", tpl.get(0).get("versionId").asText());
        jobBody.put("customerName", "Release Owner");
        jobBody.put("customerPhone", "+971500000077");
        jobBody.put("customerEmail", "release@" + RUN + ".test");
        jobBody.put("vehicleVin", "9BWZZZ377VT123459");
        jobBody.put("vehicleMake", "Toyota");
        jobBody.put("vehicleModel", "Yaris");
        jobBody.put("vehicleYear", 2022);
        jobBody.put("vehiclePlate", "FX4-REL");
        jobBody.put("odometerValue", 10);
        jobBody.put("odometerUnit", "KM");
        jobBody.put("transmission", "AUTOMATIC");
        jobBody.put("fuelType", "PETROL");
        jobBody.put("preferredLanguage", "en");
        jobBody.put("consentGranted", true);
        jobBody.put("assignedTechnicianId", techId);
        JsonNode created = json("POST", "/api/v1/workshop/jobs", wsA, jobBody, null);
        String jobId = created.path("id").asText();
        createdJobIds.add(jobId);
        assertEquals(techId, created.path("assignedTechnicianId").asText());

        json("POST", "/api/v1/platform/users/" + techId + "/disable", plat,
                Map.of("reason", "fx4 release probe"), null);

        JsonNode after = json("GET", "/api/v1/workshop/jobs/" + jobId, wsA, null);
        assertTrue(after.path("assignedTechnicianId").isNull()
                        || after.path("assignedTechnicianId").asText("").isBlank(),
                "disable releases the technician assignment: " + after.path("assignedTechnicianId"));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : createdJobIds) {
                    for (String table : List.of("platform_job_assignments",
                            "platform_job_status_history", "platform_job_approvals",
                            "platform_review_comments", "platform_notifications")) {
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
                for (String userId : createdUserIds) {
                    jdbc.update("DELETE FROM workshop_memberships WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId);
                    jdbc.update("DELETE FROM totp_recovery_codes WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId);
                    jdbc.update("DELETE FROM account_idempotency_keys WHERE actor_user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId);
                    jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", userId);
                }
                for (String workshopId : createdWorkshopIds) {
                    jdbc.update("DELETE FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))",
                            workshopId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
