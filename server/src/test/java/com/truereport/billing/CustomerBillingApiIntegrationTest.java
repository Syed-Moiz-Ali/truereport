package com.truereport.billing;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.reports.PdfRenderer;
import com.truereport.support.TestCredentials;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembership;
import com.truereport.tenancy.OrganisationMembershipBranch;
import com.truereport.tenancy.OrganisationMembershipBranchRepository;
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
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;

/**
 * M3-06 customer billing API over HTTP: the M2-02 BILLING_VIEW gate on
 * {@code /api/v1/org/billing} (the first real enforcement site), session-org
 * scoping, and cross-organisation isolation for invoice detail/PDF.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class CustomerBillingApiIntegrationTest {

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
    private WorkshopRepository workshops;
    @Autowired
    private WorkshopMembershipRepository workshopMemberships;
    @Autowired
    private OrganisationMembershipRepository orgMemberships;
    @Autowired
    private OrganisationMembershipBranchRepository orgBranches;
    @Autowired
    private SubscriptionService subscriptions;
    @Autowired
    private InvoiceService invoices;
    @Autowired
    private UsageService usage;

    @MockitoBean
    private PdfRenderer renderer;

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();
    private final List<UUID> invoiceIds = new ArrayList<>();
    private UUID orgA;
    private UUID orgB;
    private UUID workshopA;
    private UUID workshopB;
    private UUID subscriptionA;
    private UUID subscriptionB;

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    @BeforeEach
    void setUp() {
        when(renderer.render(anyString())).thenReturn(STUB_PDF);
        Organisation a = organisations.save(new Organisation(
                "M306 Org A " + RUN, "m306-a-" + RUN));
        orgA = a.getId();
        Workshop branchA = new Workshop("M306 Branch A " + RUN);
        branchA.setOrganisationId(orgA);
        workshopA = workshops.save(branchA).getId();
        subscriptionA = subscriptions.startTrial(orgA).getId();

        Organisation b = organisations.save(new Organisation(
                "M306 Org B " + RUN, "m306-b-" + RUN));
        orgB = b.getId();
        Workshop branchB = new Workshop("M306 Branch B " + RUN);
        branchB.setOrganisationId(orgB);
        workshopB = workshops.save(branchB).getId();
        subscriptionB = subscriptions.startTrial(orgB).getId();

        LocalDate periodStart = YearMonth.now().atDay(1);
        invoiceIds.add(invoices.generateForPeriod(orgA, periodStart,
                periodStart.plusMonths(1).minusDays(1)).getId());
        invoiceIds.add(invoices.generateForPeriod(orgB, periodStart,
                periodStart.plusMonths(1).minusDays(1)).getId());
        usage.incrementJobs(orgA);
        usage.incrementJobs(orgA);
        usage.incrementJobs(orgA);
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String token) {
        try {
            var req = client().method(HttpMethod.valueOf(method)).uri(path);
            if (token != null) {
                req.header("Authorization", "Bearer " + token);
            }
            ResponseEntity<String> resp = req.retrieve().toEntity(String.class);
            return new HttpResult(resp.getStatusCode().value(), parse(resp.getBody()),
                    resp.getBody());
        } catch (HttpStatusCodeException e) {
            return new HttpResult(e.getStatusCode().value(),
                    parse(e.getResponseBodyAsString()), e.getResponseBodyAsString());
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

    private User fixtureUser(String label) {
        User user = new User("m306." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M3-06 " + label);
        user.setStatus(UserStatus.ACTIVE);
        userIds.add(users.save(user).getId());
        return user;
    }

    private OrganisationMembership orgMember(UUID orgId, UUID userId, String orgRole) {
        return orgMemberships.save(new OrganisationMembership(orgId, userId, orgRole, true));
    }

    private String tokenOf(String email) {
        try {
            var req = client().post().uri("/api/v1/auth/login")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("email", email, "password", PASSWORD));
            ResponseEntity<String> resp = req.retrieve().toEntity(String.class);
            assertEquals(200, resp.getStatusCode().value(), resp.getBody());
            return parse(resp.getBody()).get("accessToken").asText();
        } catch (HttpStatusCodeException e) {
            throw new AssertionError("login failed for " + email + ": " + e.getResponseBodyAsString());
        }
    }

    @Test
    void orgOwnerAndAdminReadTheirBillingButAreaManagerAndTechnicianAreForbidden() {
        User owner = fixtureUser("owner");
        orgMember(orgA, owner.getId(), "ORG_OWNER");
        User admin = fixtureUser("admin");
        orgMember(orgA, admin.getId(), "ORG_ADMIN");
        User area = fixtureUser("area");
        OrganisationMembership areaMembership = orgMember(orgA, area.getId(), "AREA_MANAGER");
        orgBranches.save(new OrganisationMembershipBranch(areaMembership.getId(), workshopA));
        User technician = fixtureUser("tech");
        workshopMemberships.save(new WorkshopMembership(workshopA, technician.getId(),
                WorkshopRole.TECHNICIAN, true));

        String ownerToken = tokenOf(owner.getEmail());
        HttpResult summary = call("GET", "/api/v1/org/billing", ownerToken);
        assertEquals(200, summary.status(), summary.raw());
        assertEquals(orgA.toString(), summary.body().get("organisationId").asText());
        assertEquals("TRIALING", summary.body().get("status").asText());
        assertEquals("STARTER", summary.body().get("plan").get("code").asText());
        assertEquals(14900, summary.body().get("plan").get("priceMinor").asLong());
        assertEquals("AED", summary.body().get("plan").get("currency").asText());
        assertNotNull(summary.body().get("trialEndsAt").asText());
        // Jackson omits nulls (default-property-inclusion non_null).
        assertTrue(!summary.body().has("graceEndsAt"));
        assertEquals(false, summary.body().get("blocked").asBoolean());
        // Seats = distinct ACTIVE users: owner, admin, area (org) + technician (branch).
        assertEquals(4, summary.body().get("usage").get("seatsUsed").asLong());
        assertEquals(3, summary.body().get("usage").get("jobsUsed").asInt());
        assertEquals(0, summary.body().get("usage").get("jobsOverage").asLong());
        assertEquals(0, summary.body().get("usage").get("estimatedOverageMinor").asLong());

        assertEquals(200, call("GET", "/api/v1/org/billing", tokenOf(admin.getEmail())).status());

        HttpResult areaDenied = call("GET", "/api/v1/org/billing", tokenOf(area.getEmail()));
        assertEquals(403, areaDenied.status(), areaDenied.raw());
        HttpResult techDenied = call("GET", "/api/v1/org/billing", tokenOf(technician.getEmail()));
        assertEquals(403, techDenied.status(), techDenied.raw());
        assertEquals(401, call("GET", "/api/v1/org/billing", null).status());

        // View-only: the customer side has no write mapping at all.
        assertEquals(405, call("POST", "/api/v1/org/billing/invoices", ownerToken).status());
    }

    @Test
    void invoicesAreOrgScopedAndForeignIdsAreNeutral404() {
        User ownerA = fixtureUser("owner-a");
        orgMember(orgA, ownerA.getId(), "ORG_OWNER");
        User ownerB = fixtureUser("owner-b");
        orgMember(orgB, ownerB.getId(), "ORG_OWNER");
        String tokenA = tokenOf(ownerA.getEmail());

        HttpResult list = call("GET", "/api/v1/org/billing/invoices?page=0&size=10", tokenA);
        assertEquals(200, list.status(), list.raw());
        assertEquals(1, list.body().get("total").asInt());
        assertEquals(orgA.toString(),
                list.body().get("items").get(0).get("organisationId").asText());

        UUID own = invoiceIds.get(0);
        UUID foreign = invoiceIds.get(1);

        HttpResult ownDetail = call("GET", "/api/v1/org/billing/invoices/" + own, tokenA);
        assertEquals(200, ownDetail.status(), ownDetail.raw());
        assertEquals(orgA.toString(),
                ownDetail.body().get("invoice").get("organisationId").asText());

        assertEquals(404, call("GET", "/api/v1/org/billing/invoices/" + foreign, tokenA).status(),
                "another organisation's invoice must not exist for this caller");
        assertEquals(404, call("GET", "/api/v1/org/billing/invoices/" + foreign + "/pdf",
                tokenA).status());
        assertEquals(404, call("GET", "/api/v1/org/billing/invoices/" + UUID.randomUUID(),
                tokenA).status());

        // The PDF is authenticated and org-scoped.
        ResponseEntity<byte[]> pdf = client().get()
                .uri("/api/v1/org/billing/invoices/" + own + "/pdf")
                .header("Authorization", "Bearer " + tokenA)
                .retrieve().toEntity(byte[].class);
        assertEquals(200, pdf.getStatusCode().value());
        assertEquals(MediaType.APPLICATION_PDF, pdf.getHeaders().getContentType());
        assertTrue(new String(pdf.getBody(), 0, 5, StandardCharsets.US_ASCII)
                .startsWith("%PDF-"));

        // Org B sees exactly its own invoice, never A's.
        String tokenB = tokenOf(ownerB.getEmail());
        HttpResult listB = call("GET", "/api/v1/org/billing/invoices", tokenB);
        assertEquals(1, listB.body().get("total").asInt());
        assertEquals(orgB.toString(),
                listB.body().get("items").get(0).get("organisationId").asText());
        assertEquals(404, call("GET", "/api/v1/org/billing/invoices/" + own, tokenB).status());
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (UUID org : List.of(orgA, orgB)) {
                    String orgId = org.toString();
                    jdbc.update("DELETE FROM payment_records WHERE invoice_id IN"
                            + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM invoice_lines WHERE invoice_id IN"
                            + " (SELECT id FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM invoices WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM usage_counters WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_type = 'INVOICE'"
                            + " AND organisation_id = ?", orgId);
                }
                for (UUID subscription : List.of(subscriptionA, subscriptionB)) {
                    jdbc.update("DELETE FROM subscription_events WHERE subscription_id = UUID_TO_BIN(?, 0)",
                            subscription.toString());
                    jdbc.update("DELETE FROM subscriptions WHERE id = UUID_TO_BIN(?, 0)",
                            subscription.toString());
                }
                for (UUID org : List.of(orgA, orgB)) {
                    String orgId = org.toString();
                    jdbc.update("DELETE FROM organisation_membership_branches WHERE organisation_membership_id IN"
                            + " (SELECT id FROM organisation_memberships WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM organisation_memberships WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM workshop_memberships WHERE workshop_id IN"
                            + " (SELECT id FROM workshops WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM workshops WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)", orgId);
                }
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
