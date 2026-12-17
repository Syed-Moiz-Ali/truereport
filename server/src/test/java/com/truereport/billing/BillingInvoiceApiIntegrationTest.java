package com.truereport.billing;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.reports.PdfRenderer;
import com.truereport.support.TestCredentials;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * M3-03 platform billing API over HTTP: the OWNER/BILLING matcher reserved in
 * M2-01, the manual-invoice surface, the authenticated PDF endpoint (renderer
 * stubbed - the Chromium pipeline is shared with reports and covered there).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class BillingInvoiceApiIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();
    private static final byte[] STUB_PDF = "%PDF-1.7\n% stub renderer\n"
            .getBytes(StandardCharsets.US_ASCII);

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
    private SubscriptionService subscriptions;

    @MockitoBean
    private PdfRenderer renderer;

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();
    private UUID organisationId;
    private UUID subscriptionId;

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    @BeforeEach
    void setUp() {
        Organisation organisation = organisations.save(new Organisation(
                "M303 API Org " + UUID.randomUUID(), "m303-api-" + UUID.randomUUID()));
        organisationId = organisation.getId();
        subscriptionId = subscriptions.startTrial(organisationId).getId();
        when(renderer.render(anyString())).thenReturn(STUB_PDF);
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String token, Object body) {
        try {
            var req = client().method(HttpMethod.valueOf(method)).uri(path);
            if (token != null) {
                req.header("Authorization", "Bearer " + token);
            }
            if (body != null) {
                req.contentType(MediaType.APPLICATION_JSON).body(body);
            }
            ResponseEntity<String> resp = req.retrieve().toEntity(String.class);
            return new HttpResult(resp.getStatusCode().value(), parse(resp.getBody()), resp.getBody());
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
        HttpResult result = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", PASSWORD));
        assertEquals(200, result.status(), result.raw());
        return result.body().get("accessToken").asText();
    }

    private User platformFixture(String label, String platformRole) {
        User user = new User("m303." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M3-03 " + label);
        user.setStatus(UserStatus.ACTIVE);
        user.setPlatformRole(platformRole);
        userIds.add(users.save(user).getId());
        return user;
    }

    private Map<String, Object> generateBody() {
        return Map.of("organisationId", organisationId.toString(),
                "periodStart", "2026-12-01", "periodEnd", "2026-12-31");
    }

    @Test
    void billingTokenOperatesTheInvoiceSurfaceAndPdf() {
        String billing = tokenOf(platformFixture("billing", "BILLING").getEmail());

        HttpResult generated = call("POST", "/api/v1/platform/billing/invoices", billing,
                generateBody());
        assertEquals(201, generated.status(), generated.raw());
        String invoiceId = generated.body().get("invoice").get("id").asText();
        assertEquals("DRAFT", generated.body().get("invoice").get("status").asText());
        assertEquals(745, generated.body().get("invoice").get("vatMinor").asLong());
        assertEquals(15645, generated.body().get("invoice").get("totalMinor").asLong());

        HttpResult list = call("GET", "/api/v1/platform/billing/invoices?organisationId="
                + organisationId + "&page=0&size=10", billing, null);
        assertEquals(200, list.status(), list.raw());
        assertEquals(1, list.body().get("total").asInt());

        HttpResult issued = call("POST", "/api/v1/platform/billing/invoices/" + invoiceId
                + "/issue", billing, null);
        assertEquals(200, issued.status(), issued.raw());
        String number = issued.body().get("invoice").get("number").asText();
        assertTrue(number.matches("INV-\\d{4}-\\d{6}"), number);
        assertNotNull(issued.body().get("invoice").get("dueAt").asText());

        HttpResult detail = call("GET", "/api/v1/platform/billing/invoices/" + invoiceId,
                billing, null);
        assertEquals(200, detail.status(), detail.raw());
        assertEquals(number, detail.body().get("invoice").get("number").asText());
        assertEquals(1, detail.body().get("lines").size());

        // PDF: authenticated, application/pdf, real PDF header, invoice content.
        ResponseEntity<byte[]> pdf = client().get()
                .uri("/api/v1/platform/billing/invoices/" + invoiceId + "/pdf")
                .header("Authorization", "Bearer " + billing)
                .retrieve().toEntity(byte[].class);
        assertEquals(200, pdf.getStatusCode().value());
        assertEquals(MediaType.APPLICATION_PDF, pdf.getHeaders().getContentType());
        assertTrue(pdf.getHeaders().getFirst("Content-Disposition").contains(number + ".pdf"));
        assertTrue(new String(pdf.getBody(), 0, 5, StandardCharsets.US_ASCII)
                .startsWith("%PDF-"));
        ArgumentCaptor<String> html = ArgumentCaptor.forClass(String.class);
        verify(renderer).render(html.capture());
        assertTrue(html.getValue().contains(number), "template carries the number");
        assertTrue(html.getValue().contains("VAT (5%)"));

        HttpResult paid = call("POST", "/api/v1/platform/billing/invoices/" + invoiceId
                + "/payments", billing, Map.of("amountMinor", 15645, "method",
                "MANUAL_TRANSFER", "reference", "BANK-REF-1"));
        assertEquals(200, paid.status(), paid.raw());
        assertEquals("PAID", paid.body().get("invoice").get("status").asText());
        assertEquals(0, paid.body().get("balanceMinor").asLong());
    }

    @Test
    void supportRoAndWorkshopRolesAreBlocked() {
        String support = tokenOf(platformFixture("support", "SUPPORT_RO").getEmail());
        assertEquals(403, call("GET", "/api/v1/platform/billing/invoices", support, null).status(),
                "SUPPORT_RO has no access to the billing sub-path, not even reads");
        assertEquals(403, call("POST", "/api/v1/platform/billing/invoices", support,
                generateBody()).status());

        String workshop = tokenOf("admin.a@truereport.test");
        assertEquals(403, call("GET", "/api/v1/platform/billing/invoices", workshop, null).status());
        assertEquals(403, call("POST", "/api/v1/platform/billing/invoices", workshop,
                generateBody()).status());

        assertEquals(401, call("GET", "/api/v1/platform/billing/invoices", null, null).status());
    }

    @Test
    void validationAndStateErrorsKeepTheProblemShape() {
        String billing = tokenOf(platformFixture("validator", "BILLING").getEmail());

        HttpResult unknownOrg = call("POST", "/api/v1/platform/billing/invoices", billing,
                Map.of("organisationId", UUID.randomUUID().toString(),
                        "periodStart", "2026-12-01", "periodEnd", "2026-12-31"));
        assertEquals(404, unknownOrg.status(), unknownOrg.raw());

        HttpResult badPeriod = call("POST", "/api/v1/platform/billing/invoices", billing,
                Map.of("organisationId", organisationId.toString(),
                        "periodStart", "2026-12-31", "periodEnd", "2026-12-01"));
        assertEquals(422, badPeriod.status(), badPeriod.raw());
        assertEquals("INVOICE_PERIOD_INVALID", badPeriod.body().get("code").asText());

        HttpResult generated = call("POST", "/api/v1/platform/billing/invoices", billing,
                generateBody());
        String invoiceId = generated.body().get("invoice").get("id").asText();
        assertEquals(409, call("POST", "/api/v1/platform/billing/invoices/" + invoiceId
                + "/payments", billing, Map.of("amountMinor", 100, "method", "CASH",
                "reference", "R")).status(), "payments need an issued invoice");
        assertEquals(422, call("POST", "/api/v1/platform/billing/invoices/" + invoiceId
                + "/void", billing, Map.of()).status(), "void needs a reason");
        assertEquals(404, call("GET", "/api/v1/platform/billing/invoices/" + UUID.randomUUID(),
                billing, null).status());
        assertEquals(404, call("GET", "/api/v1/platform/billing/invoices/" + UUID.randomUUID()
                + "/pdf", billing, null).status());
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                String org = organisationId.toString();
                jdbc.update("DELETE FROM payment_records WHERE invoice_id IN"
                        + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", org);
                jdbc.update("DELETE FROM invoice_lines WHERE invoice_id IN"
                        + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", org);
                jdbc.update("DELETE FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0)", org);
                jdbc.update("DELETE FROM usage_counters WHERE organisation_id = UUID_TO_BIN(?, 0)", org);
                jdbc.update("DELETE FROM platform_audit_events WHERE entity_type = 'INVOICE'"
                        + " AND organisation_id = ?", org);
                jdbc.update("DELETE FROM subscription_events WHERE subscription_id = UUID_TO_BIN(?, 0)",
                        subscriptionId.toString());
                jdbc.update("DELETE FROM subscriptions WHERE id = UUID_TO_BIN(?, 0)",
                        subscriptionId.toString());
                jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)", org);
                for (UUID userId : userIds) {
                    jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                    jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
            // Best-effort cleanup mirrors the other platform API suites.
        }
    }
}
