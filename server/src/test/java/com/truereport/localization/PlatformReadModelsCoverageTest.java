package com.truereport.localization;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.security.PiiCipher;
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

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (read models): PlatformDashboardService (window clamping,
 * trend fill, status/staff/config/report aggregates, turnaround + quality
 * computation over a seeded scored job, audit activity actor resolution
 * incl. malformed actor ids) and PlatformOverviewService (workshops,
 * staff, jobs, reports, checklist health, languages, recent activity,
 * alerts, metric cards).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PlatformReadModelsCoverageTest {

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

    private static String dashed(String hex) {
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-"
                + hex.substring(12, 16) + "-" + hex.substring(16, 20) + "-" + hex.substring(20);
    }

    private void seedAuditRows() {
        String platformId = dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM users WHERE email = 'platform@truereport.test'", String.class));
        jdbc.update("""
                INSERT INTO platform_audit_events
                    (id, actor_user_id, actor_role, action_code, entity_type, entity_id,
                     reason, after_json, occurred_at, pii_protected)
                VALUES (?, ?, 'PLATFORM_ADMIN', 'FX4_ACTOR_OK', 'USER', ?, 'fulltest', '{}',
                        '2038-01-01 03:00:00', TRUE)
                """, UUID.randomUUID().toString(), platformId, UUID.randomUUID().toString());
        jdbc.update("""
                INSERT INTO platform_audit_events
                    (id, actor_user_id, actor_role, action_code, entity_type, entity_id,
                     reason, after_json, occurred_at, pii_protected)
                VALUES (?, 'not-a-uuid', 'PLATFORM_ADMIN', 'FX4_ACTOR_BAD', 'USER', 'export',
                        'fulltest', '{}', '2038-01-01 02:00:00', TRUE)
                """, UUID.randomUUID().toString());
        jdbc.update("""
                INSERT INTO platform_audit_events
                    (id, actor_user_id, actor_role, action_code, entity_type, entity_id,
                     reason, after_json, occurred_at, pii_protected)
                VALUES (?, NULL, 'SYSTEM', 'FX4_ACTOR_NONE', 'USER', ?, 'fulltest', '{}',
                        '2038-01-01 01:00:00', TRUE)
                """, UUID.randomUUID().toString(), UUID.randomUUID().toString());
    }

    private String seedScoredJob() {
        String workshopUuid = dashed(jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class));
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String job = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_email,
                 customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                 vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                 consent_granted, created_by, created_at, updated_at,
                 started_at, completed_at, published_at, score, grade_code, safety_cap_applied, organisation_id)
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6),
                        DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 90 MINUTE), UTC_TIMESTAMP(6),
                        UTC_TIMESTAMP(6), 82, 'b', TRUE, 'qa-organisation')
                """,
                job,
                workshopUuid,
                "FX4RM" + RUN,
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Readmodel Owner"),
                pii.encrypt("allowed@truereport.test"),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        String versionId = platformJobs.insertReportVersion(
                job, 1, "{}", tokens.hash("{}"), UUID.randomUUID().toString());
        String token = tokens.newToken();
        platformJobs.insertLink(job, versionId, tokens.hash(token), tokens.encrypt(token), true);
        jobIds.add(job);
        return job;
    }

    @Test
    void dashboardWindowsAggregatesAndSeededQuality() {
        String plat = tokenOf("platform@truereport.test");
        // Fresh CI databases may have no platform_jobs rows at all yet.
        seedScoredJob();

        JsonNode dash = json("GET", "/api/v1/platform/dashboard", plat, null);
        assertEquals(14, dash.path("days").asInt());
        assertEquals(14, dash.path("trend").size());
        assertTrue(dash.path("workshops").path("total").asLong() >= 2, dash.toString());
        assertTrue(dash.path("jobs").path("total").asLong() >= 1);
        assertTrue(dash.path("staff").path("admins").asLong() >= 1);
        assertEquals(4, dash.path("quality").path("grades").size(),
                "grades A-D always present: " + dash.path("quality"));

        JsonNode clampedLow = json("GET", "/api/v1/platform/dashboard?days=0", plat, null);
        assertEquals(1, clampedLow.path("days").asInt());
        assertEquals(1, clampedLow.path("trend").size());
        JsonNode clampedHigh = json("GET", "/api/v1/platform/dashboard?days=999", plat, null);
        assertEquals(90, clampedHigh.path("days").asInt());
        assertEquals(90, clampedHigh.path("trend").size());

        // Seeded scored job (above) drives turnaround + quality + template usage.
        seedAuditRows();
        JsonNode seeded = json("GET", "/api/v1/platform/dashboard?days=7", plat, null);
        assertTrue(seeded.path("quality").path("scoredJobs").asInt() >= 1,
                seeded.path("quality").toString());
        assertNotNull(seeded.path("quality").get("averageScore"));
        boolean gradeB = false;
        for (JsonNode grade : seeded.path("quality").path("grades")) {
            if ("B".equals(grade.path("grade").asText()) && grade.path("count").asLong() >= 1) {
                gradeB = true;
            }
        }
        assertTrue(gradeB, "lowercase grade_code normalized to B: " + seeded.path("quality"));
        assertTrue(seeded.path("turnaround").path("sampleSize").asInt() >= 1,
                seeded.path("turnaround").toString());
        assertTrue(seeded.path("turnaround").path("averageMinutes").asLong() >= 0);
        assertTrue(seeded.path("topTemplates").size() >= 1, seeded.path("topTemplates").toString());

        JsonNode okRow = null;
        JsonNode badRow = null;
        for (JsonNode activity : seeded.path("activity")) {
            if ("FX4_ACTOR_OK".equals(activity.path("action").asText())) {
                okRow = activity;
            }
            if ("FX4_ACTOR_BAD".equals(activity.path("action").asText())) {
                badRow = activity;
            }
        }
        assertNotNull(okRow, "seeded valid-actor activity in newest 8: " + seeded.path("activity"));
        assertTrue(okRow.path("actor").asText() != null && !okRow.path("actor").asText().isEmpty(),
                "actor display name resolved: " + okRow);
        assertNotNull(badRow, "seeded malformed-actor activity present");
        assertNull(badRow.get("actor"), "malformed actor id resolves to null actor: " + badRow);

        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("GET", "/api/v1/platform/dashboard", wsA, null));
    }

    @Test
    void overviewAggregatesAndAlerts() {
        String plat = tokenOf("platform@truereport.test");
        seedAuditRows();

        JsonNode overview = json("GET", "/api/v1/platform/overview", plat, null);
        assertTrue(overview.path("workshops").path("total").asInt() >= 2, overview.toString());
        assertTrue(overview.path("staff").path("technicians").asInt() >= 1);
        assertTrue(overview.path("checklist").path("categories").asInt() >= 1);
        assertTrue(overview.path("reports").path("published").asInt() >= 0);
        assertTrue(overview.path("metricCards").size() >= 1, overview.path("metricCards").toString());
        assertTrue(overview.path("localizedAlerts").isArray());
        boolean recentHasSeed = false;
        for (JsonNode row : overview.path("recentActivity")) {
            if ("FX4_ACTOR_OK".equals(row.path("action").asText())) {
                recentHasSeed = true;
            }
        }
        assertTrue(recentHasSeed, "recent activity includes seeded audit row: " + overview.path("recentActivity"));

        String wsA = tokenOf("admin.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("GET", "/api/v1/platform/overview", wsA, null));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                jdbc.update("DELETE FROM platform_audit_events WHERE action_code LIKE 'FX4_ACTOR_%'");
                for (String jobId : jobIds) {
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
