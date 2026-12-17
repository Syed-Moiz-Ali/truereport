package com.truereport.delivery;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.billing.UsageService;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.security.PiiCipher;
import com.truereport.support.TestCredentials;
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

import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * M5-06 end to end (M5-enterprise §G.6/§L): WhatsApp is plan-gated at request
 * time (Enterprise by default), sends through the registered {@code whatsapp}
 * provider on the delivery worker, and the monthly allowance is a hard cap
 * that ends the delivery FAILED with {@code PLAN_CAP} - while email delivery
 * of the same job keeps working.
 *
 * <p>Uses the Workshop A seed branch and restores its subscription plan and
 * usage counter afterwards, so reruns on the shared dev DB stay deterministic.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.whatsapp.provider=logging",
        "truereport.billing.enforcement.enabled=true",
        "truereport.delivery.real-recipients-enabled=false",
        "truereport.delivery.allowed-phone-recipients=+971500000777",
        "truereport.delivery.allowed-email-recipients=allowed@truereport.test",
        "truereport.delivery.email-provider=fake",
        "truereport.delivery.worker-enabled=false",
        "truereport.delivery.rate-limit-per-hour=100",
        "truereport.whatsapp.rate-per-recipient-per-hour=1000",
})
class WhatsAppDeliveryIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PHONE = "+971500000777";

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
    private DeliveryRecipientPolicy recipientPolicy;
    @Autowired
    private UsageService usageService;

    @LocalServerPort
    private int port;

    private final List<String> jobIds = new ArrayList<>();
    private final List<String> deliveryIds = new ArrayList<>();
    private String workshopId;
    private String organisationId;
    private String originalPlanId;
    private Integer originalDeliveries;

    @BeforeEach
    void setUp() {
        Object wid = jdbc.queryForObject(
                "SELECT id FROM workshops WHERE name = 'Workshop A'", Object.class);
        workshopId = uuidOf(wid);
        Object oid = jdbc.queryForObject(
                "SELECT organisation_id FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))",
                Object.class, workshopId);
        organisationId = uuidOf(oid);
        originalPlanId = uuidFromHex(jdbc.queryForObject(
                "SELECT HEX(plan_id) FROM subscriptions"
                        + " WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))",
                String.class, organisationId));
        List<Integer> counters = jdbc.queryForList(
                "SELECT deliveries_sent FROM usage_counters"
                        + " WHERE organisation_id = UNHEX(REPLACE(?, '-', '')) AND period_start = ?",
                Integer.class, organisationId, usageService.currentPeriodStart());
        originalDeliveries = counters.isEmpty() ? null : counters.get(0);
        // Clear this recipient's hourly window so reruns do not hit the rate limit.
        jdbc.update("DELETE FROM delivery_attempts WHERE delivery_request_id IN"
                + " (SELECT id FROM delivery_requests WHERE recipient_hash = ?)",
                recipientPolicy.hash(PHONE));
        jdbc.update("DELETE FROM delivery_requests WHERE recipient_hash = ?",
                recipientPolicy.hash(PHONE));
    }

    @AfterEach
    void cleanup() {
        try {
            if (originalPlanId != null) {
                setPlan(originalPlanId);
            }
            if (originalDeliveries == null) {
                jdbc.update("DELETE FROM usage_counters WHERE organisation_id ="
                                + " UNHEX(REPLACE(?, '-', '')) AND period_start = ?",
                        organisationId, usageService.currentPeriodStart());
            } else {
                jdbc.update("UPDATE usage_counters SET deliveries_sent = ? WHERE"
                                + " organisation_id = UNHEX(REPLACE(?, '-', ''))"
                                + " AND period_start = ?",
                        originalDeliveries, organisationId, usageService.currentPeriodStart());
            }
            for (String deliveryId : deliveryIds) {
                jdbc.update("DELETE FROM platform_outbox_events WHERE aggregate_id = ?",
                        deliveryId);
                jdbc.update("DELETE FROM delivery_attempts WHERE delivery_request_id ="
                        + " UNHEX(REPLACE(?, '-', ''))", deliveryId);
                jdbc.update("DELETE FROM delivery_requests WHERE id ="
                        + " UNHEX(REPLACE(?, '-', ''))", deliveryId);
            }
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    jdbc.update("DELETE FROM delivery_attempts WHERE delivery_request_id IN"
                            + " (SELECT id FROM delivery_requests WHERE job_id = ?)", jobId);
                    jdbc.update("DELETE FROM delivery_requests WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_public_links WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_report_versions WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } finally {
            jobIds.clear();
            deliveryIds.clear();
        }
    }

    // ------------------------------------------------------------------ http

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode read(String body) {
        try {
            return body == null || body.isBlank() ? null : objectMapper.readTree(body);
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

    private JsonNode json(String method, String path, String token, Object body, String idem) {
        return read(raw(method, path, token, body, idem).getBody());
    }

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()), null)
                .get("accessToken").asText();
    }

    private JsonNode send(String token, String jobId, String idem) {
        return json("POST", "/api/v1/workshop/jobs/" + jobId + "/deliveries", token,
                Map.of("channel", "WHATSAPP", "language", "en"), idem);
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

    // -------------------------------------------------------------- fixtures

    private static String uuidOf(Object value) {
        if (value instanceof byte[] b) {
            ByteBuffer bb = ByteBuffer.wrap(b);
            return new UUID(bb.getLong(), bb.getLong(8)).toString();
        }
        return String.valueOf(value);
    }

    private static String uuidFromHex(String hex) {
        if (hex == null) {
            return null;
        }
        String h = hex.length() == 32 ? hex : String.format("%32s", hex).replace(' ', '0');
        return new UUID(Long.parseUnsignedLong(h.substring(0, 16), 16),
                Long.parseUnsignedLong(h.substring(16), 16)).toString();
    }

    private String insertJob(String phone) {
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
                VALUES (?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?,
                        ?, ?, ?, 'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC',
                        'PETROL', TRUE, ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), ?)
                """,
                job,
                workshopId,
                "WA-" + job.substring(0, 8),
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("WhatsApp Owner"),
                pii.encrypt("allowed@truereport.test"),
                pii.encrypt(phone),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString(),
                organisationId);
        String versionId = platformJobs.insertReportVersion(
                job, 1, "{}", tokens.hash("{}"), UUID.randomUUID().toString());
        String token = tokens.newToken();
        platformJobs.insertLink(job, versionId, tokens.hash(token), tokens.encrypt(token), true);
        jobIds.add(job);
        return job;
    }

    private String planIdOf(String code) {
        return jdbc.queryForObject("SELECT HEX(id) FROM plans WHERE code = ?", String.class, code)
                .replaceAll("(.{8})(.{4})(.{4})(.{4})(.{12})", "$1-$2-$3-$4-$5");
    }

    private void setPlan(String planId) {
        jdbc.update("UPDATE subscriptions SET plan_id = UNHEX(REPLACE(?, '-', ''))"
                        + " WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))",
                planId, organisationId);
    }

    private int enterpriseDeliveryLimit() {
        return jdbc.queryForObject(
                "SELECT deliveries_soft_monthly FROM plans WHERE code = 'ENTERPRISE'",
                Integer.class);
    }

    private void setDeliveries(int used) {
        jdbc.update("INSERT INTO usage_counters (organisation_id, period_start, jobs_created,"
                        + " deliveries_sent, storage_bytes_snapshot, updated_at)"
                        + " VALUES (UNHEX(REPLACE(?, '-', '')), ?, 0, ?, 0, UTC_TIMESTAMP(6))"
                        + " ON DUPLICATE KEY UPDATE deliveries_sent = ?",
                organisationId, usageService.currentPeriodStart(), used, used);
    }

    private Map<String, Object> requestRow(String id) {
        return jdbc.queryForMap("SELECT status, last_error_code FROM delivery_requests"
                + " WHERE id = UNHEX(REPLACE(?, '-', ''))", id);
    }

    // ----------------------------------------------------------------- tests

    @Test
    void whatsappDeliveryIsPlanGatedThenCappedByTheMonthlyAllowance() {
        String token = tokenOf("admin.a@truereport.test");
        String job = insertJob(PHONE);

        // Starter does not include WhatsApp: the channel behaves as unavailable.
        setPlan(planIdOf("STARTER"));
        expectFail("CHANNEL_UNAVAILABLE", 422, () -> send(token, job, "wa-starter-" + RUN));

        // Enterprise includes it: queued, then sent by the whatsapp provider.
        setPlan(planIdOf("ENTERPRISE"));
        JsonNode queued = send(token, job, "wa-enterprise-" + RUN);
        assertEquals("QUEUED", queued.get("status").asText(), queued.toString());
        String requestId = queued.get("id").asText();
        deliveryIds.add(requestId);
        deliveryService.deliver(UUID.fromString(requestId));
        assertEquals("SENT", requestRow(requestId).get("status"));
        assertEquals("whatsapp", jdbc.queryForObject(
                "SELECT provider FROM delivery_attempts WHERE delivery_request_id ="
                        + " UNHEX(REPLACE(?, '-', ''))", String.class, requestId));

        // Monthly allowance used up: the next WhatsApp ends FAILED with PLAN_CAP.
        setDeliveries(enterpriseDeliveryLimit());
        JsonNode capped = send(token, job, "wa-cap-" + RUN);
        assertEquals("QUEUED", capped.get("status").asText(), capped.toString());
        String cappedId = capped.get("id").asText();
        deliveryIds.add(cappedId);
        deliveryService.deliver(UUID.fromString(cappedId));
        Map<String, Object> cappedRow = requestRow(cappedId);
        assertEquals("FAILED", cappedRow.get("status"));
        assertEquals("PLAN_CAP", cappedRow.get("last_error_code"));

        // Email delivery of the same job is still offered and works.
        JsonNode email = json("POST", "/api/v1/workshop/jobs/" + job + "/deliveries", token,
                Map.of("channel", "EMAIL", "language", "en"), "wa-email-" + RUN);
        assertEquals("QUEUED", email.get("status").asText(), email.toString());
        deliveryIds.add(email.get("id").asText());
    }

    @Test
    void nationalFormatPhoneIsRejectedBeforeQueueing() {
        String token = tokenOf("admin.a@truereport.test");
        setPlan(planIdOf("ENTERPRISE"));
        String job = insertJob("0501234567");

        expectFail("RECIPIENT_INVALID", 422, () -> send(token, job, "wa-national-" + RUN));
    }

    @Test
    void planFeatureOffAfterQueueingFailsTheWorkerWithTheReason() {
        String token = tokenOf("admin.a@truereport.test");
        String job = insertJob(PHONE);

        // Queue on Enterprise, then flip to Starter before the worker runs:
        // the async send must end FAILED with PLAN_FEATURE_DISABLED.
        setPlan(planIdOf("ENTERPRISE"));
        JsonNode queued = send(token, job, "wa-flip-" + RUN);
        String requestId = queued.get("id").asText();
        deliveryIds.add(requestId);
        setPlan(planIdOf("STARTER"));
        deliveryService.deliver(UUID.fromString(requestId));
        Map<String, Object> row = requestRow(requestId);
        assertEquals("FAILED", row.get("status"));
        assertEquals("PLAN_FEATURE_DISABLED", row.get("last_error_code"));
    }
}
