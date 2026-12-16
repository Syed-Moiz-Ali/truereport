package com.truereport.delivery;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.PiiCipher;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (delivery webhooks): HMAC verification, malformed payloads,
 * unknown provider messages, DELIVERED/FAILED application to attempt +
 * request, duplicate-event idempotency, invalid status rejection, and
 * the audit trail — all DB-asserted.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.delivery.email-provider=fake",
        "truereport.delivery.allowed-email-recipients=allowed@truereport.test",
        "truereport.delivery.worker-enabled=false",
        "truereport.delivery.webhook-secret=whsec-fulltest-2026",
})
class DeliveryWebhookCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String SECRET = "whsec-fulltest-2026";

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
    private DeliveryWebhookService webhookService;
    @Autowired
    private FakeDeliveryProvider fakeProvider;
    @Autowired
    private DeliveryRecipientPolicy recipientPolicy;
    @Autowired
    private DeliveryRequestRepository requests;
    @Autowired
    private DeliveryAttemptRepository attempts;

    @LocalServerPort
    private int port;

    private final List<String> jobIds = new ArrayList<>();

    private String sign(String payload) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(SECRET.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            return "sha256=" + HexFormat.of().formatHex(mac.doFinal(payload.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String insertJob() {
        String workshopId = jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class);
        String workshopUuid = workshopId.substring(0, 8) + "-" + workshopId.substring(8, 12)
                + "-" + workshopId.substring(12, 16) + "-" + workshopId.substring(16, 20)
                + "-" + workshopId.substring(20);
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
                workshopUuid,
                "FX4W" + RUN,
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Webhook Owner"),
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

    private String sendAndDeliver(String suffix) throws Exception {
        fakeProvider.clear();
        String jobId = insertJobWithSuffix(suffix);
        RestClient client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        String wsToken = objectMapper.readTree(client
                .post().uri("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", "admin.a@truereport.test",
                        "password", TestCredentials.devSeedPassword()))
                .retrieve().body(String.class)).get("accessToken").asText();
        JsonNode sent = objectMapper.readTree(client
                .post().uri("/api/v1/workshop/jobs/" + jobId + "/deliveries")
                .header("Authorization", "Bearer " + wsToken)
                .header("Idempotency-Key", "fx4-wh-" + suffix + "-" + RUN)
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("channel", "EMAIL", "language", "en"))
                .retrieve().body(String.class));
        UUID requestId = UUID.fromString(sent.path("id").asText());
        deliveryService.deliver(requestId);
        DeliveryAttempt attempt = attempts.findByDeliveryRequestIdOrderByAttemptNoAsc(requestId)
                .stream().findFirst().orElseThrow();
        assertNotNull(attempt.getProviderMessageId());
        return attempt.getProviderMessageId();
    }

    private String insertJobWithSuffix(String suffix) {
        String workshopHex = jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class);
        String workshopUuid = workshopHex.substring(0, 8) + "-" + workshopHex.substring(8, 12)
                + "-" + workshopHex.substring(12, 16) + "-" + workshopHex.substring(16, 20)
                + "-" + workshopHex.substring(20);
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
                workshopUuid,
                "FX4W" + suffix + RUN,
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("Webhook Owner"),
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

    private String payload(String eventId, String providerMessageId, String status) throws Exception {
        Map<String, Object> body = new java.util.LinkedHashMap<>();
        body.put("eventId", eventId);
        body.put("providerMessageId", providerMessageId);
        body.put("status", status);
        if (!"DELIVERED".equals(status)) {
            body.put("errorCode", "BOUNCED");
            body.put("errorMessage", "mailbox full");
        }
        return objectMapper.writeValueAsString(body);
    }

    private ApiException thrown(Runnable action) {
        return assertThrows(ApiException.class, action::run);
    }

    @Test
    void deliveredWebhookMarksAttemptAndRequestDeliveredOnce() throws Exception {
        String providerMessageId = sendAndDeliver("-DLV");
        String payload = payload("evt-dlv-" + RUN, providerMessageId, "DELIVERED");

        webhookService.handle("fake", payload, sign(payload));

        DeliveryAttempt attempt = attempts.findByProviderMessageId(providerMessageId).orElseThrow();
        assertEquals("DELIVERED", attempt.getStatus());
        assertNotNull(attempt.getDeliveredAt());
        DeliveryRequestEntity request = requests.findById(attempt.getDeliveryRequestId()).orElseThrow();
        assertEquals("DELIVERED", request.getStatus());
        Integer events = jdbc.queryForObject(
                "SELECT COUNT(*) FROM delivery_webhook_events WHERE provider = 'fake' AND event_id = ?",
                Integer.class, "evt-dlv-" + RUN);
        assertEquals(1, events == null ? 0 : events);
        Integer audits = jdbc.queryForObject(
                "SELECT COUNT(*) FROM audit_events WHERE action = 'DELIVERY_WEBHOOK_DELIVERED' "
                        + "AND entity_id = UNHEX(REPLACE(?, '-', ''))",
                Integer.class, request.getId().toString());
        assertTrue(audits != null && audits >= 1);

        // Duplicate delivery of the same event is a no-op (no throw, still one event row).
        webhookService.handle("fake", payload, sign(payload));
        Integer afterDup = jdbc.queryForObject(
                "SELECT COUNT(*) FROM delivery_webhook_events WHERE event_id = ?",
                Integer.class, "evt-dlv-" + RUN);
        assertEquals(1, afterDup == null ? 0 : afterDup);
    }

    @Test
    void failedWebhookMarksAttemptAndRequestFailed() throws Exception {
        String providerMessageId = sendAndDeliver("-FAIL");
        String payload = payload("evt-fail-" + RUN, providerMessageId, "FAILED");

        webhookService.handle("fake", payload, sign(payload));

        DeliveryAttempt attempt = attempts.findByProviderMessageId(providerMessageId).orElseThrow();
        assertEquals("FAILED", attempt.getStatus());
        assertEquals("BOUNCED", attempt.getErrorCode());
        DeliveryRequestEntity request = requests.findById(attempt.getDeliveryRequestId()).orElseThrow();
        assertEquals("FAILED", request.getStatus());
    }

    @Test
    void webhookRejectsBadSignatureMalformedUnknownAndInvalidStatus() throws Exception {
        String providerMessageId = sendAndDeliver("-BAD");
        String payload = payload("evt-bad-" + RUN, providerMessageId, "DELIVERED");

        assertEquals(HttpStatus.UNAUTHORIZED,
                thrown(() -> webhookService.handle("fake", payload, "sha256=deadbeef")).status());
        assertEquals("WEBHOOK_SIGNATURE_INVALID",
                thrown(() -> webhookService.handle("fake", payload, "sha256=deadbeef")).code());
        assertEquals(HttpStatus.UNAUTHORIZED,
                thrown(() -> webhookService.handle("fake", payload, null)).status());
        assertEquals(HttpStatus.UNAUTHORIZED,
                thrown(() -> webhookService.handle("fake", payload, " ")).status());

        String garbage = "{not json";
        assertEquals("WEBHOOK_INVALID",
                thrown(() -> webhookService.handle("fake", garbage, sign(garbage))).code());

        String unknown = payload("evt-unknown-" + RUN, "fake-does-not-exist", "DELIVERED");
        assertEquals(HttpStatus.NOT_FOUND,
                thrown(() -> webhookService.handle("fake", unknown, sign(unknown))).status());

        String pending = payload("evt-pend-" + RUN, providerMessageId, "PENDING");
        ApiException invalid = thrown(() -> webhookService.handle("fake", pending, sign(pending)));
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY, invalid.status());
        assertEquals("WEBHOOK_STATUS_INVALID", invalid.code());
        Integer events = jdbc.queryForObject(
                "SELECT COUNT(*) FROM delivery_webhook_events WHERE event_id = ?",
                Integer.class, "evt-pend-" + RUN);
        assertEquals(0, events == null ? 0 : events, "rejected status must not record an event");
    }

    @AfterEach
    void cleanup() {
        fakeProvider.clear();
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    jdbc.update("DELETE FROM delivery_webhook_events WHERE request_id IN "
                            + "(SELECT id FROM delivery_requests WHERE job_id = ?)", jobId);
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
