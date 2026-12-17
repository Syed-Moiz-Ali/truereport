package com.truereport.billing;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.support.TestCredentials;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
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
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M3-07 platform billing console reads over HTTP: the subscription directory
 * (paged, status-filtered), per-organisation detail and the plan catalogue
 * under the OWNER+BILLING matcher reserved in M2-01. SUPPORT_RO stays locked
 * out of the whole billing sub-path (M3-03 precedent); the invoice write
 * surface is covered by {@link BillingInvoiceApiIntegrationTest}.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PlatformBillingApiIntegrationTest {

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
    private SubscriptionService subscriptions;
    @Autowired
    private UsageService usage;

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
                "M307 API Org " + RUN, "m307-api-" + RUN));
        organisationId = organisation.getId();
        subscriptionId = subscriptions.startTrial(organisationId).getId();
        usage.incrementJobs(organisationId);
        usage.incrementJobs(organisationId);
        usage.incrementDeliveries(organisationId);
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

    private User platformFixture(String label, String platformRole) {
        User user = new User("m307." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M3-07 " + label);
        user.setStatus(UserStatus.ACTIVE);
        user.setPlatformRole(platformRole);
        userIds.add(users.save(user).getId());
        return user;
    }

    private String login(String email) {
        var req = client().post().uri("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", email, "password", PASSWORD));
        ResponseEntity<String> resp = req.retrieve().toEntity(String.class);
        assertEquals(200, resp.getStatusCode().value(), resp.getBody());
        return parse(resp.getBody()).get("accessToken").asText();
    }

    private static JsonNode itemFor(JsonNode page, UUID organisationId) {
        for (JsonNode item : page.get("items")) {
            if (organisationId.toString().equals(item.get("organisationId").asText())) {
                return item;
            }
        }
        return null;
    }

    @Test
    void ownerAndBillingReadTheDirectoryDetailAndPlans() {
        String owner = login(platformFixture("owner", "OWNER").getEmail());
        String billing = login(platformFixture("billing", "BILLING").getEmail());

        for (String token : List.of(owner, billing)) {
            HttpResult list = call("GET",
                    "/api/v1/platform/billing/subscriptions?page=0&size=100", token);
            assertEquals(200, list.status(), list.raw());
            assertEquals(0, list.body().get("page").asInt());
            assertEquals(100, list.body().get("size").asInt());
            assertTrue(list.body().get("total").asLong() >= 1);
            JsonNode first = list.body().get("items").get(0);
            assertTrue(first.get("organisationId").asText().length() == 36);
            assertTrue(!first.get("organisationName").asText().isBlank());
            assertEquals("STARTER", first.get("plan").get("code").asText());
            assertTrue(first.hasNonNull("usage"));

            HttpResult detail = call("GET",
                    "/api/v1/platform/billing/subscriptions/" + organisationId, token);
            assertEquals(200, detail.status(), detail.raw());
            assertEquals(organisationId.toString(),
                    detail.body().get("organisationId").asText());
            assertTrue(detail.body().get("organisationName").asText().startsWith("M307 API Org"));
            assertEquals("TRIALING", detail.body().get("status").asText());
            assertEquals("STARTER", detail.body().get("plan").get("code").asText());
            assertEquals(2, detail.body().get("usage").get("jobsUsed").asInt());
            assertEquals(1, detail.body().get("usage").get("deliveriesSent").asInt());
            assertTrue(detail.body().hasNonNull("currentPeriodStart"));
            assertTrue(detail.body().hasNonNull("trialEndsAt"));
            assertFalse(detail.body().get("blocked").asBoolean());

            HttpResult plans = call("GET", "/api/v1/platform/billing/plans", token);
            assertEquals(200, plans.status(), plans.raw());
            List<String> codes = new ArrayList<>();
            plans.body().forEach(plan -> codes.add(plan.get("code").asText()));
            assertTrue(codes.containsAll(List.of("STARTER", "GROWTH", "ENTERPRISE")), codes.toString());
        }
    }

    @Test
    void statusFilterPagingAndErrorsKeepTheContract() {
        String billing = login(platformFixture("filter", "BILLING").getEmail());

        HttpResult trialing = call("GET",
                "/api/v1/platform/billing/subscriptions?status=TRIALING&page=0&size=100", billing);
        assertEquals(200, trialing.status(), trialing.raw());
        assertTrue(trialing.body().get("items").size() > 0);
        for (JsonNode item : trialing.body().get("items")) {
            assertEquals("TRIALING", item.get("status").asText());
        }

        // The new org is TRIALING, so an ACTIVE filter must never return it -
        // and every row on that page is ACTIVE (the filter is the DB query).
        HttpResult active = call("GET",
                "/api/v1/platform/billing/subscriptions?status=ACTIVE&page=0&size=100", billing);
        assertEquals(200, active.status(), active.raw());
        assertNull(itemFor(active.body(), organisationId));
        for (JsonNode item : active.body().get("items")) {
            assertEquals("ACTIVE", item.get("status").asText());
        }

        HttpResult invalid = call("GET",
                "/api/v1/platform/billing/subscriptions?status=NOT_A_STATUS", billing);
        assertEquals(400, invalid.status(), invalid.raw());
        assertEquals("INVALID_STATUS_FILTER", invalid.body().get("code").asText());

        HttpResult badPage = call("GET",
                "/api/v1/platform/billing/subscriptions?page=-1", billing);
        assertEquals(400, badPage.status(), badPage.raw());
        HttpResult badSize = call("GET",
                "/api/v1/platform/billing/subscriptions?size=101", billing);
        assertEquals(400, badSize.status(), badSize.raw());

        HttpResult unknown = call("GET",
                "/api/v1/platform/billing/subscriptions/" + UUID.randomUUID(), billing);
        assertEquals(404, unknown.status(), unknown.raw());
    }

    @Test
    void supportRoAndAnonymousAreBlocked() {
        String support = login(platformFixture("support", "SUPPORT_RO").getEmail());
        for (String path : List.of("/api/v1/platform/billing/subscriptions",
                "/api/v1/platform/billing/subscriptions/" + organisationId,
                "/api/v1/platform/billing/plans",
                "/api/v1/platform/billing/invoices")) {
            assertEquals(403, call("GET", path, support).status(),
                    "SUPPORT_RO must not read " + path);
            assertEquals(401, call("GET", path, null).status(), path);
        }
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                String org = organisationId.toString();
                jdbc.update("DELETE FROM usage_counters WHERE organisation_id = UUID_TO_BIN(?, 0)", org);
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
