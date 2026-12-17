package com.truereport.billing;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.billing.api.BillingDtos.CreateInvoiceRequest;
import com.truereport.billing.api.BillingDtos.InvoiceDetailDto;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Bean;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.util.HexFormat;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;

/**
 * M3-08 gateway webhook intake over HTTP: the public endpoint (permitAll ahead
 * of the OWNER+BILLING billing matcher), signature rejection before any
 * processing, idempotent replay, the canonical payment.succeeded ledger write
 * and subscription reactivation. A test provider stands in for a future
 * Razorpay/Stripe adapter - the seam is what is under test, no vendor exists.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.billing.webhook-secret=" + PaymentWebhookIntegrationTest.TEST_SECRET,
})
class PaymentWebhookIntegrationTest {

    /** Test-only HMAC key for the stand-in provider - not a real credential. */
    static final String TEST_SECRET = "m308-webhook-seam-key-9f2b";

    private static final String PROVIDER = "TESTGATEWAY";
    private static final LocalDate PERIOD_START = LocalDate.of(2026, 12, 1);
    private static final LocalDate PERIOD_END = LocalDate.of(2026, 12, 31);

    @Autowired
    private InvoiceService invoices;
    @Autowired
    private SubscriptionRepository subscriptions;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private SubscriptionService subscriptionService;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final CurrentUser billingActor =
            new CurrentUser(UUID.randomUUID(), "m308-billing@truereport.test", "PLATFORM_BILLING",
                    null, null);

    private UUID organisationId;
    private UUID subscriptionId;

    /** Stand-in gateway adapter: HMAC-SHA256 over the raw body + canonical JSON fields. */
    static final class TestPaymentProvider implements PaymentProvider {

        private final String secret;

        TestPaymentProvider(String secret) {
            this.secret = secret;
        }

        @Override
        public String providerName() {
            return PROVIDER;
        }

        @Override
        public Checkout createCheckout(Invoice invoice) {
            throw new UnsupportedOperationException("checkout is not part of the seam test");
        }

        @Override
        public boolean verifyWebhookSignature(byte[] payload, String signature) {
            if (signature == null || signature.isBlank()) {
                return false;
            }
            try {
                Mac mac = Mac.getInstance("HmacSHA256");
                mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8),
                        "HmacSHA256"));
                String expected = "sha256=" + HexFormat.of().formatHex(mac.doFinal(payload));
                return MessageDigest.isEqual(expected.getBytes(StandardCharsets.UTF_8),
                        signature.trim().getBytes(StandardCharsets.UTF_8));
            } catch (Exception exception) {
                return false;
            }
        }

        @Override
        public WebhookEvent parseWebhook(byte[] payload) {
            try {
                JsonNode node = new ObjectMapper().readTree(payload);
                return new WebhookEvent(providerName(), node.path("eventId").asText(null),
                        node.path("type").asText(null),
                        node.path("invoiceNumber").asText(null),
                        node.path("amountMinor").asLong(0),
                        node.path("reference").asText(null));
            } catch (IOException exception) {
                throw new IllegalArgumentException("malformed test payload", exception);
            }
        }
    }

    @TestConfiguration
    static class TestGatewayConfig {
        @Bean
        PaymentProvider testGatewayProvider(
                @Value("${truereport.billing.webhook-secret}") String secret) {
            return new TestPaymentProvider(secret);
        }
    }

    record HttpResult(int status, JsonNode body, String raw) {
    }

    @BeforeEach
    void setUp() {
        Organisation organisation = organisations.save(new Organisation(
                "M308 Webhook Org " + UUID.randomUUID(), "m308-webhook-" + UUID.randomUUID()));
        organisationId = organisation.getId();
        subscriptionId = subscriptionService.startTrial(organisationId).getId();
    }

    private InvoiceDetailDto issuedInvoice() {
        InvoiceDetailDto draft = invoices.generate(billingActor,
                new CreateInvoiceRequest(organisationId, PERIOD_START, PERIOD_END, null, null),
                null);
        return invoices.issue(billingActor, draft.invoice().id(), null);
    }

    private String sign(String payload) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(TEST_SECRET.getBytes(StandardCharsets.UTF_8),
                    "HmacSHA256"));
            return "sha256=" + HexFormat.of().formatHex(
                    mac.doFinal(payload.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private String paymentPayload(String eventId, String invoiceNumber, long amountMinor) {
        return "{\"eventId\":\"" + eventId + "\",\"type\":\"payment.succeeded\","
                + "\"invoiceNumber\":\"" + invoiceNumber + "\",\"amountMinor\":" + amountMinor
                + ",\"reference\":\"GATEWAY-REF-1\"}";
    }

    private HttpResult post(String provider, String payload, String signature) {
        try {
            ResponseEntity<String> response = RestClient.builder()
                    .baseUrl("http://localhost:" + port).build()
                    .post().uri("/api/v1/platform/billing/webhooks/" + provider)
                    .header("X-Payment-Signature", signature)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(payload)
                    .retrieve().toEntity(String.class);
            return new HttpResult(response.getStatusCode().value(),
                    parse(response.getBody()), response.getBody());
        } catch (HttpStatusCodeException exception) {
            return new HttpResult(exception.getStatusCode().value(),
                    parse(exception.getResponseBodyAsString()),
                    exception.getResponseBodyAsString());
        }
    }

    private JsonNode parse(String body) {
        if (body == null || body.isBlank()) {
            return null;
        }
        try {
            return objectMapper.readTree(body);
        } catch (Exception exception) {
            return null;
        }
    }

    private int count(String query, Object... args) {
        Integer value = jdbc.queryForObject(query, Integer.class, args);
        return value == null ? 0 : value;
    }

    private int gatewayPayments(UUID invoiceId) {
        return count("SELECT COUNT(*) FROM payment_records WHERE invoice_id = UUID_TO_BIN(?, 0)"
                + " AND method = 'CARD_GATEWAY'", invoiceId.toString());
    }

    private int webhookEvents() {
        return count("SELECT COUNT(*) FROM payment_webhook_events");
    }

    // ------------------------------------------------------------------

    @Test
    void signedPaymentMarksPaidOnceAndReplayIsNoOp() {
        InvoiceDetailDto issued = issuedInvoice();
        UUID invoiceId = issued.invoice().id();
        long total = issued.invoice().totalMinor();
        // A suspended subscription must be resumed by a settling payment (M3-04 hook).
        Subscription subscription = subscriptions.findById(subscriptionId).orElseThrow();
        subscription.suspend();
        subscriptions.save(subscription);

        String payload = paymentPayload("evt_m308_paid", issued.invoice().number(), total);
        HttpResult first = post(PROVIDER, payload, sign(payload));

        assertEquals(200, first.status(), first.raw());
        assertEquals("PAID", jdbc.queryForObject(
                "SELECT status FROM invoices WHERE id = UUID_TO_BIN(?, 0)", String.class,
                invoiceId.toString()));
        assertNotNull(jdbc.queryForObject(
                "SELECT paid_at FROM invoices WHERE id = UUID_TO_BIN(?, 0)",
                Timestamp.class, invoiceId.toString()));
        assertEquals(1, gatewayPayments(invoiceId), "one CARD_GATEWAY ledger row");
        assertEquals("ACTIVE", jdbc.queryForObject(
                "SELECT status FROM subscriptions WHERE id = UUID_TO_BIN(?, 0)", String.class,
                subscriptionId.toString()), "settled payment reactivates the subscription");
        assertEquals(1, webhookEvents(), "the event is stored once");
        assertNotNull(jdbc.queryForObject(
                "SELECT processed_at FROM payment_webhook_events WHERE provider_event_id = ?",
                Timestamp.class, "evt_m308_paid"));

        // Replay of the same event: accepted, but no second payment.
        HttpResult replay = post(PROVIDER, payload, sign(payload));
        assertEquals(200, replay.status(), replay.raw());
        assertEquals(1, gatewayPayments(invoiceId), "replay never pays twice");
        assertEquals(1, webhookEvents(), "replay stores no second event");
    }

    @Test
    void invalidSignatureIsRejectedBeforeAnyProcessing() {
        InvoiceDetailDto issued = issuedInvoice();
        String payload = paymentPayload("evt_m308_forged", issued.invoice().number(),
                issued.invoice().totalMinor());

        HttpResult result = post(PROVIDER, payload, "sha256=deadbeef");

        assertEquals(401, result.status(), result.raw());
        assertEquals("WEBHOOK_SIGNATURE_INVALID", result.body().get("code").asText());
        assertEquals("ISSUED", jdbc.queryForObject(
                "SELECT status FROM invoices WHERE id = UUID_TO_BIN(?, 0)", String.class,
                issued.invoice().id().toString()));
        assertEquals(0, gatewayPayments(issued.invoice().id()));
        assertEquals(0, webhookEvents());
    }

    @Test
    void unknownProviderIs404AndManualHasNoWebhookIntake() {
        String payload = paymentPayload("evt_m308_provider", "INV-2026-000001", 100);

        assertEquals(404, post("NO-SUCH-GATEWAY", payload, "sha256=00").status());
        // The shipped manual provider has no signed webhooks: nothing verifies.
        assertEquals(401, post("MANUAL", payload, sign(payload)).status());
        assertEquals(0, webhookEvents());
    }

    @Test
    void malformedPayloadIs400AndStoresNothing() {
        String payload = "this is not a canonical event";
        HttpResult result = post(PROVIDER, payload, sign(payload));

        assertEquals(400, result.status(), result.raw());
        assertEquals("WEBHOOK_INVALID", result.body().get("code").asText());
        assertEquals(0, webhookEvents());
    }

    @Test
    void paymentEventForAnUnknownInvoiceIs404AndNotStored() {
        String payload = paymentPayload("evt_m308_missing", "INV-1999-999999", 100);

        assertEquals(404, post(PROVIDER, payload, sign(payload)).status());
        assertEquals(0, webhookEvents(), "a rejected event is not marked processed");
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                String org = organisationId.toString();
                jdbc.update("DELETE FROM payment_webhook_events WHERE provider = ?", PROVIDER);
                jdbc.update("DELETE FROM payment_records WHERE invoice_id IN"
                        + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", org);
                jdbc.update("DELETE FROM invoice_lines WHERE invoice_id IN"
                        + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", org);
                jdbc.update("DELETE FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0)", org);
                jdbc.update("DELETE FROM usage_counters WHERE organisation_id = UUID_TO_BIN(?, 0)", org);
                jdbc.update("DELETE FROM platform_audit_events WHERE organisation_id = ?", org);
                jdbc.update("DELETE FROM subscription_events WHERE subscription_id = UUID_TO_BIN(?, 0)",
                        subscriptionId.toString());
                jdbc.update("DELETE FROM subscriptions WHERE id = UUID_TO_BIN(?, 0)",
                        subscriptionId.toString());
                jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)", org);
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
            // Best-effort cleanup mirrors the other billing suites.
        }
    }
}
