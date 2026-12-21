package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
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
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;

/**
 * DEC-02 (founder 2026-12-16): management-controlled technician assignment.
 *
 * <p>A technician is bound to the one workshop assignment set by management:
 * login resolves it directly, the select endpoints refuse the technician
 * server-side, a missing or ambiguous assignment is a blocked state (never a
 * silent fallback), and a stale ORG-scope refresh row is rejected. Management
 * roles keep the selection flow.</p>
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TechnicianAssignmentIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();
    private static final String TECH = "tech.a@truereport.test";
    private static final String ADMIN = "admin.a@truereport.test";

    @Autowired
    private UserRepository users;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private WorkshopMembershipRepository memberships;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private PasswordEncoder encoder;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private com.truereport.shared.security.JwtService jwtService;

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();
    private final List<UUID> orgIds = new ArrayList<>();
    private final List<UUID> workshopIds = new ArrayList<>();

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String token, Object body) {
        try {
            ResponseEntity<String> resp;
            if ("GET".equals(method)) {
                var req = client().get().uri(path);
                if (token != null) req.header("Authorization", "Bearer " + token);
                resp = req.retrieve().toEntity(String.class);
            } else {
                var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
                if (token != null) req.header("Authorization", "Bearer " + token);
                resp = req.body(body).retrieve().toEntity(String.class);
            }
            return new HttpResult(resp.getStatusCode().value(), parse(resp.getBody()), resp.getBody());
        } catch (HttpStatusCodeException e) {
            return new HttpResult(e.getStatusCode().value(), parse(e.getResponseBodyAsString()),
                    e.getResponseBodyAsString());
        }
    }

    private JsonNode parse(String body) {
        if (body == null || body.isBlank()) return null;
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
        return result.body;
    }

    private User fixtureUser(String label) {
        User user = new User("dec02." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "DEC-02 " + label);
        userIds.add(users.save(user).getId());
        return user;
    }

    private Organisation fixtureOrg(String label) {
        Organisation org = organisations.save(
                new Organisation("DEC02 Org " + label + " " + RUN, "dec02-" + label + "-" + RUN));
        orgIds.add(org.getId());
        return org;
    }

    private Workshop fixtureWorkshop(Organisation org, String label, String status) {
        Workshop workshop = new Workshop("DEC02 Workshop " + label + " " + RUN);
        workshop.setOrganisationId(org.getId());
        workshop.setStatus(status);
        Workshop saved = workshops.save(workshop);
        workshopIds.add(saved.getId());
        return saved;
    }

    private void branchMember(UUID workshopId, UUID userId) {
        memberships.save(new WorkshopMembership(workshopId, userId, WorkshopRole.TECHNICIAN, true));
    }

    @Test
    void technicianCannotSelectOrganisationOrWorkshop() {
        JsonNode tech = login(TECH);
        String token = tech.get("accessToken").asText();
        String orgId = tech.get("memberships").get(0).get("organisationId").asText();
        String workshopId = tech.get("memberships").get(0).get("workshopId").asText();

        HttpResult org = call("POST", "/api/v1/auth/select-organisation", token,
                Map.of("organisationId", orgId));
        assertEquals(403, org.status, org.raw());
        assertEquals("TECHNICIAN_MANAGED_ASSIGNMENT", org.body.get("code").asText());

        HttpResult branch = call("POST", "/api/v1/auth/select-workshop", token,
                Map.of("workshopId", workshopId));
        assertEquals(403, branch.status, branch.raw());
        assertEquals("TECHNICIAN_MANAGED_ASSIGNMENT", branch.body.get("code").asText());
    }

    @Test
    void technicianLoginLandsDirectlyOnTheAssignedBranch() {
        JsonNode tech = login(TECH);
        assertEquals("WORKSHOP", tech.get("scope").asText());
        assertEquals("TECHNICIAN", claims(tech).getClaimAsString("role"));
        assertNotNull(tech.get("activeWorkshopId"));
        assertEquals(tech.get("memberships").get(0).get("workshopId").asText(),
                tech.get("activeWorkshopId").asText());
    }

    @Test
    void twoAssignmentsBlockInsteadOfSilentlyChoosingOne() {
        Organisation org = fixtureOrg("two");
        Workshop first = fixtureWorkshop(org, "two-a", "ACTIVE");
        Workshop second = fixtureWorkshop(org, "two-b", "ACTIVE");
        User tech = fixtureUser("two");
        branchMember(first.getId(), tech.getId());
        branchMember(second.getId(), tech.getId());

        HttpResult result = call("POST", "/api/v1/auth/login", null,
                Map.of("email", tech.getEmail(), "password", PASSWORD));
        assertEquals(409, result.status, result.raw());
        assertEquals("TECHNICIAN_ASSIGNMENT_CONFLICT", result.body.get("code").asText());
    }

    @Test
    void disabledAssignmentIsABlockedStateNotAFallback() {
        Organisation org = fixtureOrg("disabled");
        Workshop disabled = fixtureWorkshop(org, "disabled", "DISABLED");
        User tech = fixtureUser("disabled");
        branchMember(disabled.getId(), tech.getId());

        HttpResult result = call("POST", "/api/v1/auth/login", null,
                Map.of("email", tech.getEmail(), "password", PASSWORD));
        assertEquals(403, result.status, result.raw());
        assertEquals("TECHNICIAN_ASSIGNMENT_MISSING", result.body.get("code").asText());
    }

    @Test
    void staleOrgScopeRefreshRowIsRejectedForATechnician() {
        Organisation org = fixtureOrg("stale");
        Workshop workshop = fixtureWorkshop(org, "stale", "ACTIVE");
        User tech = fixtureUser("stale");
        branchMember(workshop.getId(), tech.getId());

        JsonNode signin = login(tech.getEmail());
        assertEquals("WORKSHOP", signin.get("scope").asText());
        String refresh = signin.get("refreshToken").asText();

        // Simulate a pre-fix ORG-scope selection stored on the live refresh row.
        jdbc.update("UPDATE refresh_tokens SET scope = 'ORG', workshop_id = NULL"
                + " WHERE user_id = UNHEX(REPLACE(?, '-', '')) AND revoked_at IS NULL",
                tech.getId().toString());

        HttpResult refreshed = call("POST", "/api/v1/auth/refresh", null,
                Map.of("refreshToken", refresh));
        assertEquals(401, refreshed.status, refreshed.raw());
    }

    @Test
    void managementSelectsKeepWorking() {
        JsonNode admin = login(ADMIN);
        String token = admin.get("accessToken").asText();
        String orgId = admin.get("memberships").get(0).get("organisationId").asText();
        HttpResult selected = call("POST", "/api/v1/auth/select-organisation", token,
                Map.of("organisationId", orgId));
        assertEquals(200, selected.status, selected.raw());
        assertEquals("ORG", selected.body.get("scope").asText());
        assertFalse(selected.body.get("accessToken").asText().isBlank());
    }

    private Jwt claims(JsonNode authResponse) {
        return jwtService.decode(authResponse.get("accessToken").asText());
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (UUID userId : userIds) {
                    jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                    jdbc.update("DELETE FROM workshop_memberships WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                    jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ?", userId.toString());
                    jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
                }
                for (UUID workshopId : workshopIds) {
                    jdbc.update("DELETE FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))",
                            workshopId.toString());
                }
                for (UUID orgId : orgIds) {
                    jdbc.update("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))",
                            orgId.toString());
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
        userIds.clear();
        orgIds.clear();
        workshopIds.clear();
    }
}
