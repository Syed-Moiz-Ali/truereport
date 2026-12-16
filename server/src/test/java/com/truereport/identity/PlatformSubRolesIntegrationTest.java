package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.JwtService;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M2-01: platform sub-roles (OWNER/BILLING/SUPPORT_RO) end to end — login
 * claim matrix, HTTP matcher matrix (SecurityConfig billing-first split),
 * legacy PLATFORM_ADMIN grace, defensive NULL+true -> OWNER, create-with-role
 * validation, and the last-ACTIVE-OWNER disable guard.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PlatformSubRolesIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();

    @Autowired
    private UserRepository users;
    @Autowired
    private PasswordEncoder encoder;
    @Autowired
    private JwtService jwtService;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private HierarchyService hierarchy;

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();

    private record HttpResult(int status, JsonNode body, String raw) {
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

    private JsonNode login(String email) {
        HttpResult result = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", PASSWORD));
        assertEquals(200, result.status(), result.raw());
        return result.body();
    }

    private String tokenOf(String email) {
        return login(email).get("accessToken").asText();
    }

    private User platformFixture(String label, String platformRole) {
        User user = new User("m201." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M2-01 " + label);
        user.setStatus(UserStatus.ACTIVE);
        if (platformRole != null) {
            user.setPlatformRole(platformRole);
        } else {
            // Defensive legacy shape: boolean only, sub-role NULL. M2-02
            // removed User.setPlatformAdmin, so simulate the pre-sub-role
            // row directly in SQL after saving a synced OWNER.
            user.setPlatformRole("OWNER");
        }
        userIds.add(users.save(user).getId());
        if (platformRole == null) {
            jdbc.update("UPDATE users SET platform_role = NULL "
                    + "WHERE id = UNHEX(REPLACE(?, '-', ''))", user.getId().toString());
        }
        return user;
    }

    @Test
    void loginEmitsSubRoleClaimsAndDefensiveLegacyResolvesOwner() {
        Map<String, String> expected = Map.of(
                "OWNER", "PLATFORM_OWNER",
                "BILLING", "PLATFORM_BILLING",
                "SUPPORT_RO", "PLATFORM_SUPPORT_RO");
        for (Map.Entry<String, String> entry : expected.entrySet()) {
            User user = platformFixture(entry.getKey().toLowerCase(), entry.getKey());
            Jwt jwt = jwtService.decode(tokenOf(user.getEmail()));
            assertEquals(entry.getValue(), jwt.getClaimAsString("role"), entry.getKey());
            assertEquals("PLATFORM", jwt.getClaimAsString("scope"), entry.getKey());
            assertNull(jwt.getClaimAsString("wid"), entry.getKey());
            assertNull(jwt.getClaimAsString("oid"), entry.getKey());
        }
        // Defensive: platform_role NULL + platform_admin=true -> OWNER claim.
        User legacy = platformFixture("defensive", null);
        Jwt jwt = jwtService.decode(tokenOf(legacy.getEmail()));
        assertEquals("PLATFORM_OWNER", jwt.getClaimAsString("role"));
        assertEquals("PLATFORM", jwt.getClaimAsString("scope"));
    }

    @Test
    void matcherMatrixOwnerBillingSupport() {
        String owner = tokenOf(platformFixture("mxowner", "OWNER").getEmail());
        String billing = tokenOf(platformFixture("mxbilling", "BILLING").getEmail());
        String support = tokenOf(platformFixture("mxsupport", "SUPPORT_RO").getEmail());

        // OWNER: reads and writes pass.
        assertEquals(200, call("GET", "/api/v1/platform/workshops", owner, null).status());
        HttpResult created = call("POST", "/api/v1/platform/admins", owner, Map.of(
                "email", "m201.mxcreated." + RUN + "@truereport.test",
                "displayName", "M2-01 created",
                "temporaryPassword", PASSWORD,
                "platformRole", "BILLING"));
        assertEquals(201, created.status(), created.raw());
        userIds.add(UUID.fromString(created.body().get("userId").asText()));

        // BILLING: platform reads pass; master/governance writes 403 at the
        // matcher; the reserved billing sub-path is permitted (no route -> 404).
        assertEquals(200, call("GET", "/api/v1/platform/workshops", billing, null).status());
        assertEquals(403, call("POST", "/api/v1/platform/master/categories", billing,
                Map.of()).status());
        assertEquals(403, call("POST", "/api/v1/platform/releases", billing,
                Map.of()).status());
        assertEquals(404, call("GET", "/api/v1/platform/billing/probe", billing, null).status());

        // SUPPORT_RO: reads pass; every write verb 403 at the matcher.
        assertEquals(200, call("GET", "/api/v1/platform/workshops", support, null).status());
        assertEquals(403, call("POST", "/api/v1/platform/admins", support, Map.of(
                "email", "m201.mxnope." + RUN + "@truereport.test",
                "displayName", "nope",
                "temporaryPassword", PASSWORD)).status());
        assertEquals(403, call("PUT", "/api/v1/platform/master/categories/" + UUID.randomUUID(),
                support, Map.of()).status());
        assertEquals(403, call("PATCH", "/api/v1/platform/admins/" + UUID.randomUUID() + "/disable",
                support, Map.of("reason", "probe")).status());
        assertEquals(403, call("DELETE", "/api/v1/platform/i18n/glossary/" + UUID.randomUUID(),
                support, null).status());
        // Billing sub-path is not for SUPPORT_RO even for reads.
        assertEquals(403, call("GET", "/api/v1/platform/billing/probe", support, null).status());
    }

    @Test
    void legacyPlatformAdminTokenAcceptedAsOwner() {
        User owner = platformFixture("legacyowner", "OWNER");
        JsonNode login = login(owner.getEmail());
        UUID sessionId = UUID.fromString(jwtService.decode(login.get("accessToken").asText())
                .getClaimAsString("sid"));

        // Pre-M2-01 token shape via the 5-arg compat issuer (no scope claim).
        String legacyOwner = jwtService.issueAccess(owner.getId(), owner.getEmail(),
                "PLATFORM_ADMIN", null, sessionId);
        assertEquals(200, call("GET", "/api/v1/platform/workshops", legacyOwner, null).status());
        HttpResult created = call("POST", "/api/v1/platform/admins", legacyOwner, Map.of(
                "email", "m201.legacycreated." + RUN + "@truereport.test",
                "displayName", "legacy created",
                "temporaryPassword", PASSWORD));
        assertEquals(201, created.status(), created.raw());
        userIds.add(UUID.fromString(created.body().get("userId").asText()));
        assertEquals("PLATFORM_OWNER", created.body().get("role").asText());
    }

    @Test
    void createWithRoleDefaultsValidatesAndListReturnsRoles() {
        String owner = tokenOf(platformFixture("crowner", "OWNER").getEmail());

        HttpResult billing = call("POST", "/api/v1/platform/admins", owner, Map.of(
                "email", "m201.crbilling." + RUN + "@truereport.test",
                "displayName", "M2-01 billing",
                "temporaryPassword", PASSWORD,
                "platformRole", "BILLING"));
        assertEquals(201, billing.status(), billing.raw());
        assertEquals("BILLING", billing.body().get("platformRole").asText());
        assertEquals("PLATFORM_BILLING", billing.body().get("role").asText());
        userIds.add(UUID.fromString(billing.body().get("userId").asText()));

        HttpResult invalid = call("POST", "/api/v1/platform/admins", owner, Map.of(
                "email", "m201.crbad." + RUN + "@truereport.test",
                "displayName", "M2-01 bad",
                "temporaryPassword", PASSWORD,
                "platformRole", "SUPERUSER"));
        assertEquals(400, invalid.status(), invalid.raw());

        HttpResult list = call("GET", "/api/v1/platform/admins", owner, null);
        assertEquals(200, list.status(), list.raw());
        boolean sawBilling = false;
        for (JsonNode node : list.body()) {
            if (billing.body().get("userId").asText().equals(node.get("userId").asText())) {
                sawBilling = true;
                assertEquals("BILLING", node.get("platformRole").asText());
            }
        }
        assertTrue(sawBilling, "list must include the created BILLING admin: " + list.raw());

        // BILLING account can be disabled by OWNER even though no other
        // non-owner remains afterwards (last-owner guard is OWNER-only).
        String billingId = billing.body().get("userId").asText();
        HttpResult disabled = call("PATCH", "/api/v1/platform/admins/" + billingId + "/disable",
                owner, Map.of("reason", "m201 probe"));
        assertEquals(200, disabled.status(), disabled.raw());
        assertEquals("DISABLED", disabled.body().get("status").asText());
    }

    @Test
    void lastActiveOwnerCannotBeDisabledButBillingCan() {
        User owner = platformFixture("guardowner", "OWNER");
        User billing = platformFixture("guardbilling", "BILLING");
        CurrentUser actor = new CurrentUser(owner.getId(), owner.getEmail(),
                "PLATFORM_OWNER", null, null);

        // Make `owner` the only ACTIVE effective OWNER for the probe window,
        // restoring every other owner afterwards (seeded admins included).
        List<String> others = jdbc.queryForList("""
                SELECT HEX(id) FROM users WHERE status = 'ACTIVE'
                  AND (platform_role = 'OWNER' OR (platform_role IS NULL AND platform_admin = 1))
                """, String.class);
        List<UUID> disabledIds = new ArrayList<>();
        try {
            for (String hex : others) {
                UUID id = unhex(hex);
                if (!id.equals(owner.getId())) {
                    jdbc.update("UPDATE users SET status = 'DISABLED' "
                            + "WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
                    disabledIds.add(id);
                }
            }
            ApiException guard = assertThrows(ApiException.class,
                    () -> hierarchy.disableUser(actor, owner.getId(), "probe"));
            assertEquals(409, guard.status().value());
            assertEquals("LAST_PLATFORM_ADMIN", guard.code());

            // BILLING (last non-owner shape) disables fine.
            hierarchy.disableUser(actor, billing.getId(), "probe");
            assertEquals(UserStatus.DISABLED, users.findById(billing.getId()).orElseThrow().getStatus());
        } finally {
            for (UUID id : disabledIds) {
                jdbc.update("UPDATE users SET status = 'ACTIVE' "
                        + "WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            }
        }
    }

    private static UUID unhex(String hex) {
        String h = hex.replace("-", "");
        return UUID.fromString(h.substring(0, 8) + "-" + h.substring(8, 12) + "-"
                + h.substring(12, 16) + "-" + h.substring(16, 20) + "-" + h.substring(20));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (UUID userId : userIds) {
                    jdbc.update("DELETE FROM organisation_membership_branches "
                            + "WHERE organisation_membership_id IN "
                            + "(SELECT id FROM organisation_memberships WHERE user_id = UNHEX(REPLACE(?, '-', '')))",
                            userId.toString());
                    jdbc.update("DELETE FROM organisation_memberships "
                            + "WHERE user_id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
                    jdbc.update("DELETE FROM workshop_memberships "
                            + "WHERE user_id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
                    jdbc.update("DELETE FROM refresh_tokens "
                            + "WHERE user_id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
                    jdbc.update("DELETE FROM account_idempotency_keys "
                            + "WHERE user_id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
                    jdbc.update("DELETE FROM platform_audit_events "
                            + "WHERE actor_user_id = ? OR entity_id = ?",
                            userId.toString(), userId.toString());
                    jdbc.update("DELETE FROM audit_events "
                            + "WHERE actor_user_id = UNHEX(REPLACE(?, '-', '')) "
                            + "OR entity_id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString(), userId.toString());
                    jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (Exception ignored) {
            // Best-effort cleanup mirrors JwtV2ScopeIntegrationTest.
        }
    }
}
