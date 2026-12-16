package com.truereport.delivery;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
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

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FIX.4 / IMP-47: readiness exposes channel availability, allowlist
 * enforcement and counts only (never addresses), plus per-job recipient
 * verdicts; a non-allowlisted recipient is blocked at send time with the
 * served reason, an allowlisted one proceeds.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.delivery.real-recipients-enabled=false",
        "truereport.delivery.allowed-email-recipients=allowed@truereport.test",
        "truereport.delivery.allowed-phone-recipients=+971500000001",
        "truereport.delivery.email-provider=fake",
        "truereport.delivery.worker-enabled=false",
})
class DeliveryReadinessTest {

    // Per-run idempotency keys: a leftover delivery row from an earlier run
    // on this DB must never collide with this run's sends (full-suite
    // determinism, same rule as the FIX.3 CI fix).
    private static final String RUN =
            UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PlatformJobStore jobs;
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

    private ResponseEntity<String> postRaw(String path, String token, Object body, String idem) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        if (idem != null) req.header("Idempotency-Key", idem);
        return req.body(body).retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, String token, Object body, String idem) {
        return read(postRaw(path, token, body, idem).getBody());
    }

    private JsonNode get(String path, String token) {
        String out = client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().body(String.class);
        return read(out);
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null,
                Map.of("email", email, "password", password), null).get("accessToken").asText();
    }

    private String insertJob(String workshopId, String email, String phone) {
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
                workshopId,
                "RDY-" + job.substring(0, 8),
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Readiness Owner"),
                pii.encrypt(email),
                pii.encrypt(phone),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        String versionId = jobs.insertReportVersion(
                job, 1, "{}", tokens.hash("{}"), UUID.randomUUID().toString());
        String token = tokens.newToken();
        jobs.insertLink(job, versionId, tokens.hash(token), tokens.encrypt(token), true);
        jobIds.add(job);
        return job;
    }

    @Test
    void readinessSurfacesCountsAndVerdictsWithoutAddresses() {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopAId = null;
        for (JsonNode w : get("/api/v1/platform/workshops", platTok)) {
            if ("Workshop A".equals(w.get("name").asText())) {
                workshopAId = w.get("id").asText();
            }
        }
        assertNotNull(workshopAId);
        String admTok = login("admin.a@truereport.test", TestCredentials.devSeedPassword());

        String allowedJob = insertJob(workshopAId, "allowed@truereport.test", "+971500000001");
        String strangerJob = insertJob(workshopAId, "stranger@truereport.test", "+971599999999");

        ResponseEntity<String> rawResp = client().get()
                .uri("/api/v1/workshop/delivery/readiness")
                .header("Authorization", "Bearer " + admTok)
                .retrieve().toEntity(String.class);
        assertEquals(200, rawResp.getStatusCode().value());
        String rawBody = rawResp.getBody();
        assertFalse(rawBody.contains("allowed@truereport.test"), rawBody);
        assertFalse(rawBody.contains("500000001"), rawBody);
        JsonNode readiness = read(rawBody);
        assertTrue(readiness.get("emailEnabled").asBoolean(), rawBody);
        assertFalse(readiness.get("smsEnabled").asBoolean(), rawBody);
        assertTrue(readiness.get("allowlistEnforced").asBoolean(), rawBody);
        assertEquals(1, readiness.get("emailRecipientCount").asInt(), rawBody);
        assertEquals(1, readiness.get("phoneRecipientCount").asInt(), rawBody);
        // Null verdicts are omitted from JSON (non-null inclusion policy).
        assertTrue(readiness.get("emailRecipientAllowed") == null
                || readiness.get("emailRecipientAllowed").isNull(), rawBody);
        assertTrue(readiness.get("phoneRecipientAllowed") == null
                || readiness.get("phoneRecipientAllowed").isNull(), rawBody);

        JsonNode allowed = get("/api/v1/workshop/delivery/readiness?jobId=" + allowedJob, admTok);
        assertTrue(allowed.get("emailRecipientAllowed").asBoolean(), allowed.toString());
        assertTrue(allowed.get("phoneRecipientAllowed").asBoolean(), allowed.toString());

        JsonNode stranger = get("/api/v1/workshop/delivery/readiness?jobId=" + strangerJob, admTok);
        assertFalse(stranger.get("emailRecipientAllowed").asBoolean(), stranger.toString());
        assertFalse(stranger.get("phoneRecipientAllowed").asBoolean(), stranger.toString());

        // Unknown job -> 404.
        try {
            get("/api/v1/workshop/delivery/readiness?jobId=" + UUID.randomUUID(), admTok);
            fail("unknown job readiness must 404");
        } catch (HttpClientErrorException e) {
            assertEquals(404, e.getStatusCode().value());
        }

        // Blocked recipient: served reason, no delivery created.
        try {
            postRaw("/api/v1/workshop/jobs/" + strangerJob + "/deliveries", admTok,
                    Map.of("channel", "EMAIL", "language", "en"), "rdy-blocked-" + RUN);
            fail("non-allowlisted recipient must be blocked");
        } catch (HttpClientErrorException e) {
            assertEquals(403, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains("RECIPIENT_NOT_ALLOWED"),
                    e.getResponseBodyAsString());
        }

        // Allowed recipient proceeds (queued 201).
        ResponseEntity<String> sent = postRaw(
                "/api/v1/workshop/jobs/" + allowedJob + "/deliveries", admTok,
                Map.of("channel", "EMAIL", "language", "en"), "rdy-allowed-" + RUN);
        assertEquals(201, sent.getStatusCode().value(), sent.getBody());
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    jdbc.update("DELETE FROM delivery_attempts WHERE request_id IN "
                            + "(SELECT id FROM delivery_requests WHERE job_id = ?)", jobId);
                    jdbc.update("DELETE FROM delivery_requests WHERE job_id = ?", jobId);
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
