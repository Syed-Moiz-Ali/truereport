package com.truereport.delivery;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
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

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (delivery+allowlist): request guards, send→deliver lifecycle
 * with the fake provider (failure → retry-pending → sent, dead-letter at
 * max attempts), retry endpoint idempotency, hourly rate limiting, and
 * technician/platform read scoping. DB-asserted statuses and attempts.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.delivery.email-provider=fake",
        "truereport.delivery.allowed-email-recipients=allowed@truereport.test,allowed2@truereport.test,allowed3@truereport.test,allowed4@truereport.test,allowed5@truereport.test,allowed6@truereport.test",
        "truereport.delivery.worker-enabled=false",
        "truereport.delivery.max-attempts=2",
        "truereport.delivery.retry-base-seconds=1",
        "truereport.delivery.rate-limit-per-hour=3",
})
class DeliveryLifecycleCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ALLOWED = "allowed@truereport.test";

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
    private DeliveryService deliveryService;
    @Autowired
    private FakeDeliveryProvider fakeProvider;
    @Autowired
    private DeliveryRecipientPolicy recipientPolicy;

    @LocalServerPort
    private int port;

    private final List<String> jobIds = new ArrayList<>();
    private String workshopAId;
    private String techAId;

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
        return json(method, path, token, body, null);
    }

    private JsonNode json(String method, String path, String token, Object body, String idem) {
        return read(raw(method, path, token, body, idem).getBody());
    }

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()), null)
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

    private static String bytesToUuid(byte[] b) {
        java.nio.ByteBuffer bb = java.nio.ByteBuffer.wrap(b);
        return new UUID(bb.getLong(), bb.getLong(8)).toString();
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
    }

    private String insertJob(String suffix, String status, String email, boolean consent,
                             boolean withLink) {
        setupIds();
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
                VALUES (?, ?, ?, ?, 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                job,
                workshopAId,
                "FX4D" + suffix + RUN,
                status,
                templateVersion,
                techAId,
                pii.encrypt("Delivery Owner"),
                email == null ? null : pii.encrypt(email),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                consent,
                UUID.randomUUID().toString());
        String versionId = platformJobs.insertReportVersion(
                job, 1, "{}", tokens.hash("{}"), UUID.randomUUID().toString());
        if (withLink) {
            String token = tokens.newToken();
            platformJobs.insertLink(job, versionId, tokens.hash(token), tokens.encrypt(token), true);
        }
        jobIds.add(job);
        return job;
    }

    private String sendPath(String jobId) {
        return "/api/v1/workshop/jobs/" + jobId + "/deliveries";
    }

    private JsonNode send(String wsTok, String jobId, String channel, String idem) {
        return json("POST", sendPath(jobId), wsTok,
                Map.of("channel", channel, "language", "en"), idem);
    }

    @BeforeEach
    void resetRateWindows() {
        // The hourly rate limit counts persisted rows; clear this class's
        // recipients so reruns on a shared dev DB stay deterministic.
        jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
        try {
            for (String addr : List.of(ALLOWED, "allowed2@truereport.test", "allowed3@truereport.test",
                    "allowed4@truereport.test", "allowed5@truereport.test", "allowed6@truereport.test")) {
                jdbc.update("DELETE FROM delivery_attempts WHERE delivery_request_id IN "
                        + "(SELECT id FROM delivery_requests WHERE recipient_hash = ?)",
                        recipientPolicy.hash(addr));
                jdbc.update("DELETE FROM delivery_requests WHERE recipient_hash = ?",
                        recipientPolicy.hash(addr));
            }
        } finally {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
        }
    }

    @Test
    void requestGuards() {
        String wsA = tokenOf("admin.a@truereport.test");
        String ready = insertJob("-GRD", "PUBLISHED", ALLOWED, true, true);

        expectFail("CHANNEL_INVALID", 422, () -> raw("POST", sendPath(ready), wsA,
                Map.of("channel", "PIGEON", "language", "en"), "fx4-ch-" + RUN));
        expectFail("CHANNEL_UNAVAILABLE", 422, () -> raw("POST", sendPath(ready), wsA,
                Map.of("channel", "SMS", "language", "en"), "fx4-sms-" + RUN));
        expectFail("LANGUAGE_INVALID", 422, () -> raw("POST", sendPath(ready), wsA,
                Map.of("channel", "EMAIL", "language", "xx"), "fx4-lang-" + RUN));
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                sendPath(UUID.randomUUID().toString()), wsA,
                Map.of("channel", "EMAIL", "language", "en"), "fx4-404-" + RUN));

        String unpublished = insertJob("-UNP", "IN_PROGRESS", ALLOWED, true, true);
        expectFail("REPORT_NOT_READY", 409, () -> raw("POST", sendPath(unpublished), wsA,
                Map.of("channel", "EMAIL", "language", "en"), "fx4-unpub-" + RUN));

        String noLink = insertJob("-NOL", "PUBLISHED", ALLOWED, true, false);
        expectFail("REPORT_NOT_READY", 409, () -> raw("POST", sendPath(noLink), wsA,
                Map.of("channel", "EMAIL", "language", "en"), "fx4-nolink-" + RUN));

        String noConsent = insertJob("-NOC", "PUBLISHED", ALLOWED, false, true);
        expectFail("CONSENT_REQUIRED", 422, () -> raw("POST", sendPath(noConsent), wsA,
                Map.of("channel", "EMAIL", "language", "en"), "fx4-noconsent-" + RUN));

        String noRecipient = insertJob("-NOR", "PUBLISHED", null, true, true);
        expectFail("RECIPIENT_MISSING", 422, () -> raw("POST", sendPath(noRecipient), wsA,
                Map.of("channel", "EMAIL", "language", "en"), "fx4-norecip-" + RUN));

        String stranger = insertJob("-STR", "PUBLISHED", "stranger@truereport.test", true, true);
        expectFail("RECIPIENT_NOT_ALLOWED", 403, () -> raw("POST", sendPath(stranger), wsA,
                Map.of("channel", "EMAIL", "language", "en"), "fx4-stranger-" + RUN));
    }

    @Test
    void sendThenDeliverMarksSent() {
        fakeProvider.clear();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-SND", "PUBLISHED", "allowed2@truereport.test", true, true);

        JsonNode sent = send(wsA, jobId, "EMAIL", "fx4-send-" + RUN);
        assertEquals("QUEUED", sent.path("status").asText());
        assertEquals("a***@truereport.test", sent.path("recipientMasked").asText());
        UUID requestId = UUID.fromString(sent.path("id").asText());

        deliveryService.deliver(requestId);

        JsonNode after = json("GET", sendPath(jobId), wsA, null);
        JsonNode row = after.get(0);
        assertEquals("SENT", row.path("status").asText(), row.toString());
        assertEquals(1, row.path("attempts").asInt());
        assertEquals(1, row.path("attemptHistory").size());
        JsonNode attempt0 = row.path("attemptHistory").get(0);
        assertEquals("SENT", attempt0.path("status").asText());
        assertEquals(1, attempt0.path("attemptNo").asInt());
        assertEquals("fake", attempt0.path("provider").asText());
        assertTrue(attempt0.path("providerMessageId").asText().startsWith("fake-"),
                attempt0.toString());
        assertFalse(attempt0.path("sentAt").asText().isEmpty(), attempt0.toString());
        assertTrue(attempt0.path("deliveredAt").asText().isEmpty(),
                "fake provider accepts but does not deliver: " + attempt0);
        Integer requested = jdbc.queryForObject(
                "SELECT COUNT(*) FROM audit_events WHERE action = 'DELIVERY_REQUESTED' "
                        + "AND entity_id = UNHEX(REPLACE(?, '-', ''))",
                Integer.class, requestId.toString());
        assertEquals(1, requested == null ? 0 : requested);
        Integer sentAudits = jdbc.queryForObject(
                "SELECT COUNT(*) FROM audit_events WHERE action = 'DELIVERY_SENT' "
                        + "AND entity_id = UNHEX(REPLACE(?, '-', ''))",
                Integer.class, requestId.toString());
        assertEquals(1, sentAudits == null ? 0 : sentAudits);
        assertNotEquals(null, fakeProvider.lastMessage());
        assertTrue(fakeProvider.lastMessage().recipient().contains("allowed2@"));

        // Delivering a terminal request is a no-op (attempt count unchanged).
        deliveryService.deliver(requestId);
        JsonNode again = json("GET", sendPath(jobId), wsA, null).get(0);
        assertEquals(1, again.path("attempts").asInt());
    }

    @Test
    void failureRetriesThenSendsAfterBackoffDue() {
        fakeProvider.clear();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-RET", "PUBLISHED", "allowed3@truereport.test", true, true);
        JsonNode sent = send(wsA, jobId, "EMAIL", "fx4-retry-" + RUN);
        UUID requestId = UUID.fromString(sent.path("id").asText());

        fakeProvider.failNext(1);
        deliveryService.deliver(requestId);
        JsonNode afterFail = json("GET", sendPath(jobId), wsA, null).get(0);
        assertEquals("RETRY_PENDING", afterFail.path("status").asText());
        assertEquals("FAKE_PROVIDER_FAILURE", afterFail.path("lastErrorCode").asText());
        assertEquals(1, afterFail.path("attempts").asInt());
        assertEquals("RETRY_PENDING",
                afterFail.path("attemptHistory").get(0).path("status").asText());
        assertEquals("FAKE_PROVIDER_FAILURE",
                afterFail.path("attemptHistory").get(0).path("errorCode").asText());

        // Not yet due: immediate re-deliver is a no-op.
        deliveryService.deliver(requestId);
        assertEquals("RETRY_PENDING",
                json("GET", sendPath(jobId), wsA, null).get(0).path("status").asText());

        // Force due via the retry endpoint (entity-consistent timestamps).
        json("POST", sendPath(jobId) + "/" + requestId + "/retry", wsA, Map.of(),
                "fx4-force-due-" + RUN);
        deliveryService.deliver(requestId);
        JsonNode afterRetry = json("GET", sendPath(jobId), wsA, null).get(0);
        assertEquals("SENT", afterRetry.path("status").asText());
        assertEquals(2, afterRetry.path("attempts").asInt());
        assertEquals(2, afterRetry.path("attemptHistory").size());
    }

    @Test
    void deadLetterAtMaxAttempts() {
        fakeProvider.clear();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-DLQ", "PUBLISHED", "allowed4@truereport.test", true, true);
        JsonNode sent = send(wsA, jobId, "EMAIL", "fx4-dlq-" + RUN);
        UUID requestId = UUID.fromString(sent.path("id").asText());

        fakeProvider.failNext(10);
        deliveryService.deliver(requestId); // attempt 1 of max 2
        // Force due by 6h so the past instant survives TIMESTAMP read
        // conversion on non-UTC dev boxes (CI runs UTC).
        int updatedRows = jdbc.update(
                "UPDATE delivery_requests SET next_attempt_at = "
                        + "DATE_SUB(UTC_TIMESTAMP(), INTERVAL 6 HOUR) "
                        + "WHERE id = UNHEX(REPLACE(?, '-', ''))",
                requestId.toString());
        assertEquals(1, updatedRows);
        deliveryService.deliver(requestId); // attempt 2 → dead letter

        JsonNode row = json("GET", sendPath(jobId), wsA, null).get(0);
        assertEquals("DEAD_LETTER", row.path("status").asText(), row.toString());
        assertEquals("FAKE_PROVIDER_FAILURE", row.path("lastErrorCode").asText());
        assertEquals("DEAD_LETTER",
                row.path("attemptHistory").get(1).path("status").asText());
    }

    @Test
    void retryEndpointIdempotencyAndGuards() {
        fakeProvider.clear();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-RTY", "PUBLISHED", "allowed5@truereport.test", true, true);
        JsonNode sent = send(wsA, jobId, "EMAIL", "fx4-rty-" + RUN);
        String requestId = sent.path("id").asText();
        String retryPath = sendPath(jobId) + "/" + requestId + "/retry";

        // QUEUED is not retryable.
        expectFail("DELIVERY_NOT_RETRYABLE", 409,
                () -> raw("POST", retryPath, wsA, Map.of(), "fx4-rty-early-" + RUN));

        fakeProvider.failNext(1);
        deliveryService.deliver(UUID.fromString(requestId));

        JsonNode retried = json("POST", retryPath, wsA, Map.of(), "fx4-rty-key-" + RUN);
        assertEquals("QUEUED", retried.path("status").asText());

        // Same retry key replays (even though status is QUEUED again).
        JsonNode replayed = json("POST", retryPath, wsA, Map.of(), "fx4-rty-key-" + RUN);
        assertEquals("QUEUED", replayed.path("status").asText());

        fakeProvider.clear();
        // Force due by 6h so the past instant survives TIMESTAMP read
        // conversion on non-UTC dev boxes (CI runs UTC).
        jdbc.update("UPDATE delivery_requests SET next_attempt_at = "
                        + "DATE_SUB(UTC_TIMESTAMP(), INTERVAL 6 HOUR) "
                        + "WHERE id = UNHEX(REPLACE(?, '-', ''))",
                requestId);
        deliveryService.deliver(UUID.fromString(requestId));
        JsonNode afterSecond = json("GET", sendPath(jobId), wsA, null).get(0);
        assertEquals("SENT", afterSecond.path("status").asText(), afterSecond.toString());

        // Terminal SENT cannot be retried with a fresh key.
        expectFail("DELIVERY_NOT_RETRYABLE", 409,
                () -> raw("POST", retryPath, wsA, Map.of(), "fx4-rty-late-" + RUN));
        // Unknown delivery id → 404.
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                sendPath(jobId) + "/" + UUID.randomUUID() + "/retry", wsA, Map.of(), "fx4-rty-404-" + RUN));
    }

    @Test
    void rateLimitBlocksThirdSendWithinHour() {
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-RLM", "PUBLISHED", "allowed6@truereport.test", true, true);
        send(wsA, jobId, "EMAIL", "fx4-rl-1-" + RUN);
        send(wsA, jobId, "EMAIL", "fx4-rl-2-" + RUN);
        send(wsA, jobId, "EMAIL", "fx4-rl-3-" + RUN);
        expectFail("DELIVERY_RATE_LIMITED", 429, () -> raw("POST", sendPath(jobId), wsA,
                Map.of("channel", "EMAIL", "language", "en"), "fx4-rl-4-" + RUN));
    }

    @Test
    void technicianAndPlatformReadScoping() {
        setupIds();
        String wsA = tokenOf("admin.a@truereport.test");
        String jobId = insertJob("-SCO", "PUBLISHED", ALLOWED, true, true);
        send(wsA, jobId, "EMAIL", "fx4-scope-" + RUN);

        CurrentUser assignedTech = new CurrentUser(UUID.fromString(techAId),
                "tech.a@truereport.test", "TECHNICIAN", UUID.fromString(workshopAId), null);
        var techList = deliveryService.forTechnician(assignedTech, UUID.fromString(jobId));
        assertEquals(1, techList.size());

        CurrentUser otherTech = new CurrentUser(UUID.randomUUID(), "other@truereport.test",
                "TECHNICIAN", UUID.fromString(workshopAId), null);
        ApiException reassigned = org.junit.jupiter.api.Assertions.assertThrows(ApiException.class,
                () -> deliveryService.forTechnician(otherTech, UUID.fromString(jobId)));
        assertEquals("JOB_REASSIGNED", reassigned.code());

        CurrentUser workshopAdmin = new CurrentUser(UUID.randomUUID(), "admin.a@truereport.test",
                "WORKSHOP_ADMIN", UUID.fromString(workshopAId), null);
        assertEquals("NOT_FOUND", org.junit.jupiter.api.Assertions.assertThrows(ApiException.class,
                () -> deliveryService.forTechnician(workshopAdmin, UUID.fromString(jobId))).code());

        CurrentUser platform = new CurrentUser(UUID.randomUUID(), "platform@truereport.test",
                "PLATFORM_ADMIN", null, null);
        assertTrue(deliveryService.forPlatform(platform).stream()
                .anyMatch(d -> d.status() != null), "platform sees deliveries");
        assertEquals("NOT_FOUND", org.junit.jupiter.api.Assertions.assertThrows(ApiException.class,
                () -> deliveryService.forPlatform(workshopAdmin)).code());

        // requireAdmin guards: technicians get the neutral 404 on admin surfaces.
        assertEquals("NOT_FOUND", org.junit.jupiter.api.Assertions.assertThrows(ApiException.class,
                () -> deliveryService.forAdmin(assignedTech, UUID.fromString(jobId))).code());
        assertEquals("NOT_FOUND", org.junit.jupiter.api.Assertions.assertThrows(ApiException.class,
                () -> deliveryService.readiness(assignedTech, UUID.fromString(jobId))).code());
        assertEquals("NOT_FOUND", org.junit.jupiter.api.Assertions.assertThrows(ApiException.class,
                () -> deliveryService.retry(assignedTech, UUID.fromString(jobId),
                        UUID.randomUUID(), "fx4-guard-" + RUN)).code());

        // Platform list is newest-first.
        String secondJob = insertJob("-ORD", "PUBLISHED", ALLOWED, true, true);
        send(tokenOf("admin.a@truereport.test"), secondJob, "EMAIL", "fx4-order-" + RUN);
        java.util.List<com.truereport.delivery.api.DeliveryDto> platformList =
                deliveryService.forPlatform(platform);
        int firstIdx = -1;
        int secondIdx = -1;
        for (int i = 0; i < platformList.size(); i++) {
            if (platformList.get(i).channel() != null && platformList.get(i).status() != null) {
                // match by job via DTO id not exposed per-job; use creation order check below
            }
        }
        assertTrue(platformList.size() >= 2);
        assertTrue(platformList.get(0).createdAt().compareTo(platformList.get(1).createdAt()) >= 0,
                "platform list sorted newest first: " + platformList.get(0).createdAt()
                        + " vs " + platformList.get(1).createdAt());
    }

    @AfterEach
    void cleanup() {
        fakeProvider.clear();
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    jdbc.update("DELETE FROM delivery_attempts WHERE delivery_request_id IN "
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
