package com.truereport.billing;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * M7-05 public pricing endpoint over HTTP (M7-go-to-market §F/§G.6):
 * anonymous 200, ACTIVE plans only in sort order, the exact display shape, and
 * a GET-only surface. The expected values are read from the catalogue itself,
 * so a founder-edited plan row stays the single source of truth.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PublicPlansEndpointTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PlanRepository planRepository;

    @LocalServerPort
    private int port;

    private final List<String> insertedCodes = new ArrayList<>();

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    /** Copies the seeded STARTER row, changing only the fields this test reasons about. */
    private void insertPlan(String code, boolean active, int sortOrder) {
        jdbc.update("""
                INSERT INTO plans (id, code, name, price_minor, currency, vat_rate_bps,
                                   included_seats, included_branches, included_jobs_monthly,
                                   storage_soft_bytes, deliveries_soft_monthly, active, sort_order,
                                   created_at, updated_at, version)
                SELECT UUID_TO_BIN(?, 1), ?, ?, price_minor, currency, vat_rate_bps,
                       included_seats, included_branches, included_jobs_monthly,
                       storage_soft_bytes, deliveries_soft_monthly, ?, ?,
                       UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0
                FROM plans WHERE code = 'STARTER'
                """, UUID.randomUUID().toString(), code, "QA " + code, active, sortOrder);
        insertedCodes.add(code);
    }

    @AfterEach
    void cleanup() {
        for (String code : insertedCodes) {
            jdbc.update("DELETE FROM plans WHERE code = ?", code);
        }
        insertedCodes.clear();
    }

    @Test
    void publicPlansAreAnonymousActiveOnlySortedAndShaped() throws Exception {
        String active = "QA_ACTIVE_" + RUN;
        String inactive = "QA_INACTIVE_" + RUN;
        insertPlan(active, true, 0);
        insertPlan(inactive, false, 50);

        var response = client().get().uri("/api/v1/public/plans")
                .retrieve().toEntity(String.class);
        assertEquals(200, response.getStatusCode().value(), "no authentication required");
        JsonNode body = objectMapper.readTree(response.getBody());
        assertTrue(body.isArray(), "a bare array, like the platform plan list");

        List<String> codes = new ArrayList<>();
        body.forEach(plan -> codes.add(plan.get("code").asText()));
        assertTrue(codes.containsAll(List.of("STARTER", "GROWTH", "ENTERPRISE")),
                "the seeded catalogue is exposed: " + codes);
        assertFalse(codes.contains(inactive), "inactive plans must never appear");
        assertTrue(codes.indexOf(active) >= 0 && codes.indexOf(active) < codes.indexOf("STARTER"),
                "sort_order ascending: QA plan (0) before STARTER: " + codes);

        JsonNode qa = null;
        for (JsonNode plan : body) {
            if (active.equals(plan.get("code").asText())) {
                qa = plan;
            }
        }
        assertTrue(qa != null, "active QA plan is listed");
        assertEquals("QA " + active, qa.get("name").asText());
        assertEquals("AED", qa.get("currency").asText());
        assertEquals(6, qa.size(), "code, name, priceAed, currency, vatPercent, limits");

        Plan starter = planRepository.findByCode(Plan.STARTER_CODE).orElseThrow();
        JsonNode starterNode = null;
        for (JsonNode plan : body) {
            if (Plan.STARTER_CODE.equals(plan.get("code").asText())) {
                starterNode = plan;
            }
        }
        assertTrue(starterNode != null);
        assertEquals(Money.format(starter.getPriceMinor()), starterNode.get("priceAed").asText(),
                "price excl. VAT from the DB row, two decimals");
        assertEquals(Money.percent(starter.getVatRateBps()), starterNode.get("vatPercent").asText(),
                "VAT labelled from the DB rate, not hard-coded");
        JsonNode limits = starterNode.get("limits");
        assertEquals(starter.getIncludedSeats(), limits.get("seats").asInt());
        assertEquals(starter.getIncludedBranches(), limits.get("branches").asInt());
        assertEquals(starter.getIncludedJobsMonthly(), limits.get("jobsMonthly").asInt());
        assertEquals(starter.getStorageSoftBytes() / (1024L * 1024L * 1024L),
                limits.get("storageGb").asLong());
        assertEquals(starter.getDeliveriesSoftMonthly(), limits.get("deliveriesMonthly").asInt());
    }

    @Test
    void plansEndpointIsReadOnly() {
        try {
            client().post().uri("/api/v1/public/plans").retrieve().toBodilessEntity();
            fail("POST must not be public");
        } catch (HttpClientErrorException.Unauthorized expected) {
            // GET is permitAll; every other method falls through to authenticated.
        }
    }
}
