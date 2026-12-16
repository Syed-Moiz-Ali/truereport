package com.truereport.jobs;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.security.PiiCipher;
import com.truereport.support.TestCredentials;
import io.micrometer.core.instrument.MeterRegistry;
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
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (legacy jobs): WorkshopJobService archive reads over HTTP —
 * status/search filtering (invalid filter 400), per-status counts with
 * Dubai-today finalized tally, assignment history, template-missing DTO
 * tolerance, and workshop-admin scoping.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class LegacyJobsCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String BASE = "/api/v1/workshop/legacy/jobs";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private MeterRegistry meterRegistry;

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

    private String insertJob(String status, LocalDateTime finalizedAt) {
        String jobId = UUID.randomUUID().toString();
        jobIds.add(jobId);
        String reference = "FX4LEG-" + status + "-" + RUN
                + jobId.substring(0, 4).toUpperCase();
        executeForeignKeysOff("""
                INSERT INTO inspection_jobs
                    (id, workshop_id, reference, status, template_version_id,
                     assigned_technician_id, created_by, customer_name, customer_phone,
                     vehicle_make, vehicle_model, vehicle_year, vehicle_vin, vehicle_plate,
                     scope, finalized_at, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')), ?, ?,
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), ?, ?, 'Toyota', 'Yaris', 2022, ?, ?,
                        'FULL', ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                jobId, workshopAId().toString(), reference, status,
                UUID.randomUUID().toString(), userId("tech.a@truereport.test").toString(),
                userId("admin.a@truereport.test").toString(),
                pii.encrypt("Legacy Owner"), pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"), pii.encrypt("FX4-LEG"),
                finalizedAt);
        return jobId;
    }

    private JsonNode counts(String wsA) {
        return json("GET", BASE + "/counts", wsA, null);
    }

    private double legacyCounter(String path, String outcome) {
        var counter = meterRegistry.find("legacy.endpoint")
                .tags("path", path, "outcome", outcome).counter();
        return counter == null ? 0 : counter.count();
    }

    @Test
    void legacyCallsAreMeteredWithNormalizedPathIncluding404s() {
        String wsA = tokenOf("admin.a@truereport.test");
        String countsPath = "/workshop/legacy/jobs/counts";
        String assignmentsPath = "/workshop/legacy/jobs/{id}/assignments";
        double countsBefore = legacyCounter(countsPath, "served");
        double assignmentsBefore = legacyCounter(assignmentsPath, "served");

        counts(wsA);
        String missing = UUID.randomUUID().toString();
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", BASE + "/" + missing + "/assignments", wsA, null));
        // Refused before the controller, still traffic: the filter runs ahead of security.
        expectFail("UNAUTHENTICATED", 401, () -> raw("GET", BASE + "/counts", null, null));

        assertEquals(countsBefore + 2, legacyCounter(countsPath, "served"), 0.0);
        assertEquals(assignmentsBefore + 1, legacyCounter(assignmentsPath, "served"), 0.0);
        assertNull(meterRegistry.find("legacy.endpoint")
                        .tag("path", "/workshop/legacy/jobs/" + missing + "/assignments")
                        .counter(),
                "raw ids must never become tag values");
    }

    @Test
    void countsTallyEveryStatusIncludingDubaiToday() {
        String wsA = tokenOf("admin.a@truereport.test");
        JsonNode before = counts(wsA);

        ZoneId dubai = ZoneId.of("Asia/Dubai");
        LocalDateTime finalizedTodayUtc = LocalDate.now(dubai).atTime(12, 0)
                .atZone(dubai).withZoneSameInstant(ZoneOffset.UTC).toLocalDateTime();
        insertJob("DRAFT", null);
        insertJob("SCHEDULED", null);
        insertJob("ASSIGNED", null);
        insertJob("IN_PROGRESS", null);
        insertJob("READY_TO_FINALIZE", null);
        insertJob("FINALIZED", finalizedTodayUtc);
        insertJob("FINALIZED", LocalDateTime.of(2020, 1, 1, 12, 0));
        insertJob("CANCELLED", null);

        JsonNode after = counts(wsA);
        assertEquals(before.path("draft").asLong() + 1, after.path("draft").asLong());
        assertEquals(before.path("scheduled").asLong() + 1, after.path("scheduled").asLong());
        assertEquals(before.path("assigned").asLong() + 1, after.path("assigned").asLong());
        assertEquals(before.path("inProgress").asLong() + 1, after.path("inProgress").asLong());
        assertEquals(before.path("readyToFinalize").asLong() + 1,
                after.path("readyToFinalize").asLong());
        assertEquals(before.path("finalized").asLong() + 2, after.path("finalized").asLong());
        assertEquals(before.path("finalizedToday").asLong() + 1,
                after.path("finalizedToday").asLong(), "only today's Dubai finalization counts");
        assertEquals(before.path("cancelled").asLong() + 1, after.path("cancelled").asLong());
        assertEquals(before.path("total").asLong() + 8, after.path("total").asLong());
    }

    @Test
    void listFiltersSearchAndDtoTolerance() {
        String wsA = tokenOf("admin.a@truereport.test");
        String draftId = insertJob("DRAFT", null);
        insertJob("CANCELLED", null);

        JsonNode drafts = json("GET", BASE + "?status=DRAFT", wsA, null);
        assertTrue(drafts.toString().contains(draftId), drafts.toString());
        assertTrue(!drafts.toString().contains("FX4LEG-CANCELLED"), drafts.toString());

        JsonNode searched = json("GET", BASE + "?search=FX4LEG-DRAFT-" + RUN, wsA, null);
        assertEquals(1, searched.size(), searched.toString());
        assertEquals(draftId, searched.get(0).path("id").asText());
        assertEquals("", searched.get(0).path("templateName").asText(),
                "missing template version degrades to an empty name");

        expectFail("INVALID_FILTER", 400,
                () -> raw("GET", BASE + "?status=BOGUS", wsA, null));

        String tech = tokenOf("tech.a@truereport.test");
        expectFail("FORBIDDEN", 403, () -> raw("GET", BASE, tech, null));
        String wsB = tokenOf("admin.b@truereport.test");
        JsonNode otherWorkshop = json("GET", BASE + "?search=FX4LEG-DRAFT-" + RUN, wsB, null);
        assertEquals(0, otherWorkshop.size(), "another workshop sees none of these jobs");
    }

    @Test
    void assignmentHistoryReads() {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("ASSIGNED", null);
        UUID techId = userId("tech.a@truereport.test");
        UUID adminId = userId("admin.a@truereport.test");
        executeForeignKeysOff("""
                INSERT INTO job_assignments
                    (id, workshop_id, job_id, technician_id, assigned_by, assigned_at,
                     unassigned_at, reason)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), UTC_TIMESTAMP(6),
                        DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 1 DAY), 'fx4 closed')
                """,
                UUID.randomUUID().toString(), workshopAId().toString(), jobId,
                techId.toString(), adminId.toString());
        executeForeignKeysOff("""
                INSERT INTO job_assignments
                    (id, workshop_id, job_id, technician_id, assigned_by, assigned_at, reason)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), UTC_TIMESTAMP(6), 'fx4 open')
                """,
                UUID.randomUUID().toString(), workshopAId().toString(), jobId,
                techId.toString(), adminId.toString());

        JsonNode history = json("GET", BASE + "/" + jobId + "/assignments", wsA, null);
        assertEquals(2, history.size(), history.toString());
        assertTrue(history.toString().contains("fx4 open"), history.toString());
        assertTrue(history.toString().contains(techId.toString()), history.toString());

        expectFail("NOT_FOUND", 404, () -> raw("GET",
                BASE + "/" + UUID.randomUUID() + "/assignments", wsA, null));
    }

    @AfterEach
    void cleanup() {
        for (String jobId : jobIds) {
            deleteQuietly("DELETE FROM job_assignments WHERE job_id = UNHEX(REPLACE(?, '-', ''))",
                    jobId);
            deleteQuietly("DELETE FROM inspection_jobs WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    jobId);
        }
    }
}
