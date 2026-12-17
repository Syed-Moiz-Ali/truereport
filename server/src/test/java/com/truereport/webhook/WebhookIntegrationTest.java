package com.truereport.webhook;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.shared.outbox.OutboxEvent;
import com.truereport.shared.outbox.OutboxEventRepository;
import com.truereport.shared.outbox.OutboxWriter;
import com.truereport.support.TestCredentials;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembership;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-04 end to end (M5-enterprise §F/§G/§H/§J/§L): org webhook API role
 * matrix and org isolation, the signed test ping, outbox fan-out, signed
 * delivery against a real local HTTP receiver, retry/backoff to DEAD and the
 * outbox transaction contract.
 *
 * <p>Hermetic: the background dispatcher is disabled and each unit is driven
 * directly; the receiver is an in-process JDK HttpServer on loopback (the
 * private-target guard is explicitly opened for it).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.webhook.worker-enabled=false",
        "truereport.webhook.allow-private-targets=true",
        "truereport.webhook.max-attempts=3",
        "truereport.webhook.request-timeout-ms=3000",
})
class WebhookIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();

    @Autowired
    private UserRepository users;
    @Autowired
    private PasswordEncoder encoder;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private OrganisationMembershipRepository orgMemberships;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private WorkshopMembershipRepository workshopMemberships;
    @Autowired
    private WebhookSubscriptionRepository subscriptionRepository;
    @Autowired
    private WebhookDeliveryRepository deliveryRepository;
    @Autowired
    private OutboxEventRepository outboxRepository;
    @Autowired
    private OutboxWriter outboxWriter;
    @Autowired
    private WebhookFanOut fanOut;
    @Autowired
    private WebhookDeliveryWorker deliveryWorker;
    @Autowired
    private PlatformTransactionManager transactionManager;

    @LocalServerPort
    private int port;

    private HttpServer receiver;
    private final List<RecordedRequest> received = new CopyOnWriteArrayList<>();
    private volatile int receiverStatus = 200;

    private final List<UUID> userIds = new ArrayList<>();
    private final List<UUID> organisationIds = new ArrayList<>();
    private final List<UUID> workshopIds = new ArrayList<>();
    private final List<String> outboxAggregateIds = new ArrayList<>();

    private UUID orgA;
    private UUID orgB;
    private String run;
    private String orgAdminToken;
    private String workshopAdminToken;
    private String areaManagerToken;

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    private record RecordedRequest(String eventId, String eventType, String timestamp,
                                   String signature, String deliveryId, String payload) {
    }

    // ----------------------------------------------------------------- setup

    @BeforeEach
    void setUp() throws IOException {
        // Per-test suffix: a leftover row from an earlier run (shared dev DB)
        // can never collide with this run's slugs/emails.
        run = RUN + UUID.randomUUID().toString().substring(0, 6);
        receiver = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        receiver.createContext("/hook", exchange -> {
            byte[] body = exchange.getRequestBody().readAllBytes();
            var headers = exchange.getRequestHeaders();
            received.add(new RecordedRequest(
                    headers.getFirst(WebhookSigner.EVENT_ID_HEADER),
                    headers.getFirst(WebhookSigner.EVENT_TYPE_HEADER),
                    headers.getFirst(WebhookSigner.TIMESTAMP_HEADER),
                    headers.getFirst(WebhookSigner.SIGNATURE_HEADER),
                    headers.getFirst(WebhookSigner.DELIVERY_ID_HEADER),
                    new String(body, StandardCharsets.UTF_8)));
            exchange.sendResponseHeaders(receiverStatus, -1);
            exchange.close();
        });
        receiver.start();

        orgA = organisations.save(new Organisation("M504 Org A " + run, "m504a-" + run)).getId();
        orgB = organisations.save(new Organisation("M504 Org B " + run, "m504b-" + run)).getId();
        organisationIds.add(orgA);
        organisationIds.add(orgB);
        User orgAdmin = fixtureUser("orgadmin");
        orgMemberships.save(new OrganisationMembership(orgA, orgAdmin.getId(), "ORG_ADMIN", true));
        orgAdminToken = tokenOf(orgAdmin.getEmail());
        User workshopAdmin = fixtureUser("wsadmin");
        Workshop branch = new Workshop("M504 Branch " + run);
        branch.setOrganisationId(orgA);
        UUID branchId = workshops.save(branch).getId();
        workshopIds.add(branchId);
        workshopMemberships.save(new WorkshopMembership(branchId, workshopAdmin.getId(),
                WorkshopRole.WORKSHOP_ADMIN, true));
        workshopAdminToken = tokenOf(workshopAdmin.getEmail());
        User areaManager = fixtureUser("areamanager");
        orgMemberships.save(new OrganisationMembership(orgA, areaManager.getId(),
                "AREA_MANAGER", true));
        areaManagerToken = tokenOf(areaManager.getEmail());
    }

    @AfterEach
    void cleanup() {
        try {
            receiver.stop(0);
            received.clear();
            for (UUID id : organisationIds) {
                String uuid = id.toString();
                jdbc.update("DELETE d FROM webhook_deliveries d"
                        + " JOIN webhook_subscriptions s ON s.id = d.subscription_id"
                        + " WHERE s.organisation_id = UNHEX(REPLACE(?, '-', ''))", uuid);
                jdbc.update("DELETE FROM webhook_subscriptions"
                        + " WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", uuid);
                // platform_audit_events.organisation_id is VARCHAR(36) (V166).
                jdbc.update("DELETE FROM platform_audit_events WHERE organisation_id = ?", uuid);
            }
            for (String aggregateId : outboxAggregateIds) {
                jdbc.update("DELETE FROM platform_outbox_events WHERE aggregate_id = ?",
                        aggregateId);
            }
            for (UUID id : organisationIds) {
                jdbc.update("DELETE FROM organisation_memberships"
                        + " WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            }
            for (UUID id : workshopIds) {
                // refresh_tokens references the workshop: clear them first.
                jdbc.update("DELETE FROM refresh_tokens"
                        + " WHERE workshop_id = UNHEX(REPLACE(?, '-', ''))", id.toString());
                jdbc.update("DELETE FROM workshop_memberships"
                        + " WHERE workshop_id = UNHEX(REPLACE(?, '-', ''))", id.toString());
                jdbc.update("DELETE FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
            }
            for (UUID id : userIds) {
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
                jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
            }
            for (UUID id : organisationIds) {
                jdbc.update("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
            }
        } finally {
            userIds.clear();
            organisationIds.clear();
            workshopIds.clear();
            outboxAggregateIds.clear();
        }
    }

    private User fixtureUser(String label) {
        User user = new User("m504." + label + "." + run + "@truereport.test",
                encoder.encode(PASSWORD), "M5-04 " + label);
        user.setStatus(UserStatus.ACTIVE);
        user = users.save(user);
        userIds.add(user.getId());
        return user;
    }

    private String receiverUrl() {
        return "http://127.0.0.1:" + receiver.getAddress().getPort() + "/hook";
    }

    // ------------------------------------------------------------------- http

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String jwt, Object body) {
        try {
            var req = client().method(HttpMethod.valueOf(method)).uri(path);
            if (jwt != null) {
                req.header("Authorization", "Bearer " + jwt);
            }
            if (body != null) {
                req.contentType(MediaType.APPLICATION_JSON).body(body);
            }
            ResponseEntity<String> resp = req.retrieve().toEntity(String.class);
            return new HttpResult(resp.getStatusCode().value(), parse(resp.getBody()),
                    resp.getBody());
        } catch (HttpStatusCodeException e) {
            return new HttpResult(e.getStatusCode().value(), parse(e.getResponseBodyAsString()),
                    e.getResponseBodyAsString());
        }
    }

    private JsonNode parse(String body) {
        if (body == null || body.isBlank()) {
            return null;
        }
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            return null;
        }
    }

    private String tokenOf(String email) {
        HttpResult login = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", PASSWORD));
        assertEquals(200, login.status(), login.raw());
        return login.body().get("accessToken").asText();
    }

    // --------------------------------------------------------------- fixtures

    private HttpResult createWebhook(String jwt, String url, List<String> events) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("url", url);
        body.put("events", events);
        return call("POST", "/api/v1/org/webhooks", jwt, body);
    }

    private String createWebhookWithSecret(List<String> events) {
        HttpResult created = createWebhook(orgAdminToken, receiverUrl(), events);
        assertEquals(201, created.status(), created.raw());
        return created.body().get("secret").asText();
    }

    private String publishEvent(UUID organisationId, String aggregateId, String eventType) {
        TransactionTemplate tx = new TransactionTemplate(transactionManager);
        outboxAggregateIds.add(aggregateId);
        return tx.execute(status -> outboxWriter.publish("JOB", aggregateId, eventType,
                organisationId, Map.of("jobId", aggregateId, "reference", "REF-" + aggregateId)));
    }

    private WebhookDelivery onlyDelivery(UUID subscriptionId) {
        List<WebhookDelivery> all =
                deliveryRepository.findBySubscriptionIdOrderByCreatedAtDesc(
                        subscriptionId, org.springframework.data.domain.PageRequest.of(0, 10))
                        .getContent();
        assertEquals(1, all.size(), "expected exactly one delivery row");
        return all.get(0);
    }

    private UUID subscriptionIdOf(UUID organisationId) {
        return subscriptionRepository.findByOrganisationIdOrderByCreatedAtDesc(organisationId)
                .get(0).getId();
    }

    private void deleteDeliveries() {
        for (UUID id : organisationIds) {
            jdbc.update("DELETE d FROM webhook_deliveries d"
                    + " JOIN webhook_subscriptions s ON s.id = d.subscription_id"
                    + " WHERE s.organisation_id = UNHEX(REPLACE(?, '-', ''))",
                    id.toString());
        }
    }

    private String expectedSignature(String secret, RecordedRequest request) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            String signed = request.eventId() + "." + request.timestamp() + "."
                    + request.payload();
            return "sha256=" + HexFormat.of().formatHex(
                    mac.doFinal(signed.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private void fanOutUntilDone(String eventId) {
        for (int i = 0; i < 200; i++) {
            OutboxEvent row = outboxRepository.findById(eventId).orElseThrow();
            if (!OutboxEvent.STATUS_PENDING.equals(row.getStatus())) {
                return;
            }
            fanOut.fanOutNext();
        }
        org.junit.jupiter.api.Assertions.fail("Outbox event was not fanned out: " + eventId);
    }

    private int count(String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    // ---------------------------------------------------------------- tests

    @Test
    void apiCrudRoleMatrixAndOrgIsolation() {
        HttpResult created = createWebhook(orgAdminToken, receiverUrl(),
                List.of(WebhookEventType.JOB_CREATED, WebhookEventType.REPORT_READY));
        assertEquals(201, created.status(), created.raw());
        String id = created.body().get("webhook").get("id").asText();
        String secret = created.body().get("secret").asText();
        assertTrue(secret.startsWith(WebhookService.SECRET_PREFIX), secret);
        assertTrue(created.body().get("webhook").get("active").asBoolean());
        assertEquals(2, created.body().get("webhook").get("events").size());
        assertFalse(created.body().get("webhook").has("secret"));

        // The secret is never echoed by a read, and is encrypted at rest.
        HttpResult listed = call("GET", "/api/v1/org/webhooks", orgAdminToken, null);
        assertEquals(200, listed.status(), listed.raw());
        assertFalse(listed.raw().contains(secret), "list must never echo the signing secret");
        assertEquals(1, listed.body().size());
        byte[] stored = jdbc.queryForObject(
                "SELECT secret_enc FROM webhook_subscriptions"
                        + " WHERE id = UNHEX(REPLACE(?, '-', ''))", byte[].class, id);
        assertNotNull(stored);
        assertFalse(new String(stored, StandardCharsets.UTF_8).contains(secret));

        // §J: only ORG_OWNER/ORG_ADMIN manage webhooks.
        assertEquals(403, createWebhook(workshopAdminToken, receiverUrl(),
                List.of(WebhookEventType.JOB_CREATED)).status());
        assertEquals(403, createWebhook(areaManagerToken, receiverUrl(),
                List.of(WebhookEventType.JOB_CREATED)).status());
        assertEquals(403, call("GET", "/api/v1/org/webhooks", workshopAdminToken, null).status());
        assertEquals(403, call("GET", "/api/v1/org/webhooks", areaManagerToken, null).status());

        // Cross-org ids are a neutral 404 on every sub-path.
        assertEquals(404, call("DELETE", "/api/v1/org/webhooks/" + id, otherOrgAdminToken(),
                null).status());
        assertEquals(404, call("POST", "/api/v1/org/webhooks/" + id + "/test",
                otherOrgAdminToken(), null).status());
        assertEquals(404, call("GET", "/api/v1/org/webhooks/" + id + "/deliveries",
                otherOrgAdminToken(), null).status());
        // ... while the owner still sees it.
        assertEquals(200, call("GET", "/api/v1/org/webhooks/" + id + "/deliveries",
                orgAdminToken, null).status());

        // Invalid input is a field validation error, not a crash.
        HttpResult badUrl = createWebhook(orgAdminToken, "ftp://example.com", 
                List.of(WebhookEventType.JOB_CREATED));
        assertEquals(422, badUrl.status(), badUrl.raw());
        assertEquals("WEBHOOK_URL_INVALID", badUrl.body().get("code").asText());
        HttpResult badEvent = createWebhook(orgAdminToken, receiverUrl(), List.of("NOPE"));
        assertEquals(422, badEvent.status(), badEvent.raw());
        assertEquals("WEBHOOK_EVENT_UNKNOWN", badEvent.body().get("code").asText());
        HttpResult noEvents = createWebhook(orgAdminToken, receiverUrl(), List.of());
        assertEquals(422, noEvents.status(), noEvents.raw());

        // DELETE deactivates (history stays readable), idempotently.
        assertEquals(204, call("DELETE", "/api/v1/org/webhooks/" + id, orgAdminToken,
                null).status());
        assertEquals(204, call("DELETE", "/api/v1/org/webhooks/" + id, orgAdminToken,
                null).status());
        HttpResult after = call("GET", "/api/v1/org/webhooks", orgAdminToken, null);
        assertFalse(after.body().get(0).get("active").asBoolean());
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events"
                + " WHERE action_code = 'WEBHOOK_DELETED' AND entity_id = ?", id));
    }

    /** A second org admin, created lazily for the cross-org checks. */
    private String otherOrgToken;

    private String otherOrgAdminToken() {
        if (otherOrgToken == null) {
            User other = fixtureUser("orgbadmin");
            orgMemberships.save(new OrganisationMembership(orgB, other.getId(), "ORG_ADMIN", true));
            otherOrgToken = tokenOf(other.getEmail());
        }
        return otherOrgToken;
    }

    @Test
    void testPingIsSignedAndLogged() throws Exception {
        String secret = createWebhookWithSecret(List.of(WebhookEventType.JOB_CREATED));
        String id = call("GET", "/api/v1/org/webhooks", orgAdminToken, null)
                .body().get(0).get("id").asText();

        HttpResult ping = call("POST", "/api/v1/org/webhooks/" + id + "/test",
                orgAdminToken, null);
        assertEquals(200, ping.status(), ping.raw());
        assertTrue(ping.body().get("delivered").asBoolean(), ping.raw());
        assertEquals(200, ping.body().get("responseStatus").asInt());

        assertEquals(1, received.size());
        RecordedRequest request = received.get(0);
        assertEquals(WebhookEventType.PING, request.eventType());
        assertTrue(request.eventId().startsWith("ping-"), request.eventId());
        assertNotNull(request.timestamp());
        assertNotNull(request.deliveryId());
        assertEquals(expectedSignature(secret, request), request.signature());

        // The ping appears in the delivery log as a SENT row.
        HttpResult log = call("GET", "/api/v1/org/webhooks/" + id + "/deliveries",
                orgAdminToken, null);
        assertEquals(200, log.status(), log.raw());
        assertEquals(1, log.body().get("total").asInt());
        JsonNode row = log.body().get("items").get(0);
        assertEquals(WebhookDelivery.STATUS_SENT, row.get("status").asText());
        assertEquals(WebhookEventType.PING, row.get("eventType").asText());
        assertEquals(1, row.get("attempts").asInt());
        assertEquals(200, row.get("responseStatus").asInt());

        // An inactive subscription cannot be pinged.
        assertEquals(204, call("DELETE", "/api/v1/org/webhooks/" + id, orgAdminToken,
                null).status());
        HttpResult inactive = call("POST", "/api/v1/org/webhooks/" + id + "/test",
                orgAdminToken, null);
        assertEquals(409, inactive.status(), inactive.raw());
    }

    @Test
    void fanOutCreatesOneDeliveryPerMatchingActiveSubscription() {
        String secret = createWebhookWithSecret(List.of(WebhookEventType.JOB_CREATED));
        String subscriptionId = call("GET", "/api/v1/org/webhooks", orgAdminToken, null)
                .body().get(0).get("id").asText();
        // A subscription of another org must never receive org A's events.
        HttpResult otherCreated = createWebhook(otherOrgAdminToken(), receiverUrl(),
                List.of(WebhookEventType.JOB_CREATED));
        assertEquals(201, otherCreated.status(), otherCreated.raw());

        String aggregateId = UUID.randomUUID().toString();
        String eventId = publishEvent(orgA, aggregateId, WebhookEventType.JOB_CREATED);
        UUID subId = subscriptionIdOf(orgA);
        fanOutUntilDone(eventId);
        assertEquals(WebhookDelivery.STATUS_PENDING, onlyDelivery(subId).getStatus());
        assertEquals(eventId, onlyDelivery(subId).getEventId());

        // Idempotent fan-out: re-pending the same event adds no second delivery.
        jdbc.update("UPDATE platform_outbox_events SET status = 'PENDING' WHERE id = ?", eventId);
        fanOutUntilDone(eventId);
        onlyDelivery(subId);

        // Deliver: signed with the subscription secret, matching the receiver.
        deliveryWorker.deliver(onlyDelivery(subId).getId());
        WebhookDelivery sent = onlyDelivery(subId);
        assertEquals(WebhookDelivery.STATUS_SENT, sent.getStatus());
        assertEquals(1, sent.getAttempts());
        assertEquals(1, received.size());
        assertEquals(expectedSignature(secret, received.get(0)), received.get(0).signature());
        assertEquals(WebhookEventType.JOB_CREATED, received.get(0).eventType());
        assertEquals(eventId, received.get(0).eventId());
        JsonNode payload = parse(received.get(0).payload());
        assertEquals(eventId, payload.get("eventId").asText());
        assertEquals(orgA.toString(), payload.get("organisationId").asText());
        assertEquals(aggregateId, payload.get("data").get("jobId").asText());

        // After deactivation the fan-out skips the subscription.
        jdbc.update("UPDATE webhook_subscriptions SET active = FALSE"
                + " WHERE id = UNHEX(REPLACE(?, '-', ''))", subscriptionId);
        deleteDeliveries();
        String skippedEvent = publishEvent(orgA, UUID.randomUUID().toString(),
                WebhookEventType.JOB_CREATED);
        fanOutUntilDone(skippedEvent);
        assertTrue(deliveryRepository.findBySubscriptionIdOrderByCreatedAtDesc(
                subId, org.springframework.data.domain.PageRequest.of(0, 10)).isEmpty());
    }

    @Test
    void failedDeliveryRetriesWithBackoffThenDies() {
        createWebhookWithSecret(List.of(WebhookEventType.JOB_CREATED));
        UUID subId = subscriptionIdOf(orgA);
        receiverStatus = 500;
        String eventId = publishEvent(orgA, UUID.randomUUID().toString(),
                WebhookEventType.JOB_CREATED);
        fanOutUntilDone(eventId);
        UUID deliveryId = onlyDelivery(subId).getId();

        deliveryWorker.deliver(deliveryId);
        WebhookDelivery first = onlyDelivery(subId);
        assertEquals(WebhookDelivery.STATUS_PENDING, first.getStatus());
        assertEquals(1, first.getAttempts());
        assertEquals(500, first.getResponseStatus());
        assertNotNull(first.getNextRetryAt(), "a failed attempt schedules the next retry");
        // Entity timestamps round-trip in the UTC domain the Clock writes, so
        // compare against the UTC clock (the JVM zone only affects raw SQL reads).
        long firstDelaySeconds = java.time.Duration.between(
                LocalDateTime.now(ZoneOffset.UTC), first.getNextRetryAt()).toSeconds();
        assertTrue(firstDelaySeconds > 30 && firstDelaySeconds <= 60,
                "first backoff is ~1 minute, was " + firstDelaySeconds + "s");

        // Not due yet: another tick is a no-op.
        deliveryWorker.deliver(deliveryId);
        assertEquals(1, onlyDelivery(subId).getAttempts());

        // Force due by 6h so the past instant survives TIMESTAMP read
        // conversion on non-UTC dev boxes (CI runs UTC) - same convention as
        // DeliveryLifecycleCoverageTest. Second attempt backs off ~5 minutes.
        forceDue(deliveryId);
        deliveryWorker.deliver(deliveryId);
        WebhookDelivery second = onlyDelivery(subId);
        assertEquals(2, second.getAttempts());
        assertEquals(WebhookDelivery.STATUS_PENDING, second.getStatus());
        long secondDelay = java.time.Duration.between(
                LocalDateTime.now(ZoneOffset.UTC), second.getNextRetryAt()).getSeconds();
        assertTrue(secondDelay > 240 && secondDelay <= 300,
                "second backoff is ~5 minutes, was " + secondDelay + "s");

        // Third failure exhausts the test's attempt budget (max-attempts=3) -> DEAD.
        forceDue(deliveryId);
        deliveryWorker.deliver(deliveryId);
        WebhookDelivery dead = onlyDelivery(subId);
        assertEquals(WebhookDelivery.STATUS_DEAD, dead.getStatus());
        assertEquals(3, dead.getAttempts());
        assertEquals(3, received.size(), "every attempt reached the receiver");
    }

    private void forceDue(UUID deliveryId) {
        assertEquals(1, jdbc.update("UPDATE webhook_deliveries SET next_retry_at = "
                        + "DATE_SUB(UTC_TIMESTAMP(), INTERVAL 6 HOUR) "
                        + "WHERE id = UNHEX(REPLACE(?, '-', ''))",
                deliveryId.toString()));
    }

    @Test
    void nonRetryableResponseFailsImmediately() {
        createWebhookWithSecret(List.of(WebhookEventType.JOB_CREATED));
        UUID subId = subscriptionIdOf(orgA);
        receiverStatus = 404;
        String eventId = publishEvent(orgA, UUID.randomUUID().toString(),
                WebhookEventType.JOB_CREATED);
        fanOutUntilDone(eventId);

        deliveryWorker.deliver(onlyDelivery(subId).getId());

        WebhookDelivery failed = onlyDelivery(subId);
        assertEquals(WebhookDelivery.STATUS_FAILED, failed.getStatus());
        assertEquals(1, failed.getAttempts());
        assertEquals(404, failed.getResponseStatus());
    }

    @Test
    void outboxWriteJoinsTheBusinessTransactionOrFailsLoudly() {
        // MANDATORY propagation: no transaction -> loud failure.
        assertThrows(org.springframework.transaction.IllegalTransactionStateException.class,
                () -> outboxWriter.publish("JOB", UUID.randomUUID().toString(),
                        WebhookEventType.JOB_CREATED, orgA, Map.of()));

        // Rollback of the business transaction leaves no outbox row.
        String rolledBackId = UUID.randomUUID().toString();
        outboxAggregateIds.add(rolledBackId);
        TransactionTemplate tx = new TransactionTemplate(transactionManager);
        assertThrows(IllegalStateException.class, () -> tx.execute(status -> {
            outboxWriter.publish("JOB", rolledBackId, WebhookEventType.JOB_CREATED, orgA,
                    Map.of());
            throw new IllegalStateException("business failure");
        }));
        assertEquals(0, outboxRepository.findByAggregateIdOrderByCreatedAtAsc(rolledBackId)
                .size());

        // Commit: exactly one PENDING row whose payload eventId is the row id.
        String committedId = UUID.randomUUID().toString();
        String eventId = publishEvent(orgA, committedId, WebhookEventType.JOB_CREATED);
        List<OutboxEvent> rows =
                outboxRepository.findByAggregateIdOrderByCreatedAtAsc(committedId);
        assertEquals(1, rows.size());
        OutboxEvent row = rows.get(0);
        assertEquals(eventId, row.getId());
        assertEquals(OutboxEvent.STATUS_PENDING, row.getStatus());
        assertEquals(WebhookEventType.JOB_CREATED, row.getEventType());
        JsonNode payload = parse(row.getPayloadJson());
        assertEquals(eventId, payload.get("eventId").asText());
        assertEquals(orgA.toString(), payload.get("organisationId").asText());
        assertNotNull(payload.get("occurredAt"));
    }
}
