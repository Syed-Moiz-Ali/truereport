package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobTokenService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.JwtService;
import com.truereport.shared.security.PiiCipher;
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
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M1-03: JWT v2 claims + CurrentUser v2 scope resolution + select endpoints.
 *
 * Matcher note (M1 §J / cross-cutting Future table): SecurityConfig matchers
 * are UNCHANGED in M1-03 — workshop/** still requires the WORKSHOP_ADMIN
 * role claim and technician/** the TECHNICIAN claim. Org-role tokens
 * (ORG_OWNER/ORG_ADMIN/AREA_MANAGER) admitted to /workshop/** is M2 matcher
 * work; until then §G.2 strictness holds (ORG-scope tokens rejected on
 * branch routes). This test pins the ORG-scope rejection, not the org-role
 * WORKSHOP-scope matcher behaviour.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class JwtV2ScopeIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();

    @Autowired
    private UserRepository users;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private WorkshopMembershipRepository workshopMemberships;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private OrganisationMembershipRepository orgMemberships;
    @Autowired
    private OrganisationMembershipBranchRepository orgBranches;
    @Autowired
    private PasswordEncoder encoder;
    @Autowired
    private JwtService jwtService;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PlatformJobStore jobs;
    @Autowired
    private PlatformJobTokenService tokens;
    @Autowired
    private PiiCipher pii;

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();
    private final List<UUID> orgIds = new ArrayList<>();
    private final List<UUID> workshopIds = new ArrayList<>();
    private final List<String> jobIds = new ArrayList<>();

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
                if (token != null) {
                    req.header("Authorization", "Bearer " + token);
                }
                resp = req.retrieve().toEntity(String.class);
            } else {
                var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
                if (token != null) {
                    req.header("Authorization", "Bearer " + token);
                }
                resp = req.body(body).retrieve().toEntity(String.class);
            }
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

    private JsonNode login(String email, String password) {
        HttpResult result = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", password));
        assertEquals(200, result.status(), result.raw());
        return result.body();
    }

    private Jwt claims(JsonNode authResponse) {
        return jwtService.decode(authResponse.get("accessToken").asText());
    }

    private User fixtureUser(String label) {
        User user = new User("m103." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M1-03 " + label);
        user.setStatus(UserStatus.ACTIVE);
        userIds.add(users.save(user).getId());
        return user;
    }

    private Organisation fixtureOrg(String label) {
        Organisation org = organisations.save(
                new Organisation("M103 Org " + label + " " + RUN, "m103-" + label + "-" + RUN));
        orgIds.add(org.getId());
        return org;
    }

    private Workshop fixtureWorkshop(Organisation org, String label) {
        Workshop workshop = new Workshop("M103 Workshop " + label + " " + RUN);
        workshop.setOrganisationId(org.getId());
        Workshop saved = workshops.save(workshop);
        workshopIds.add(saved.getId());
        return saved;
    }

    private void branchMember(UUID workshopId, UUID userId, WorkshopRole role, boolean primary) {
        workshopMemberships.save(new WorkshopMembership(workshopId, userId, role, primary));
    }

    private OrganisationMembership orgMember(UUID orgId, UUID userId, String orgRole) {
        return orgMemberships.save(new OrganisationMembership(orgId, userId, orgRole, true));
    }

    private void assignBranch(OrganisationMembership membership, UUID workshopId) {
        orgBranches.save(new OrganisationMembershipBranch(membership.getId(), workshopId));
    }

    private List<String> organisationIds(JsonNode authOrMe) {
        List<String> ids = new ArrayList<>();
        for (JsonNode org : authOrMe.get("organisations")) {
            ids.add(org.get("id").asText());
        }
        return ids;
    }

    private String roleForOrg(JsonNode authOrMe, UUID orgId) {
        for (JsonNode org : authOrMe.get("organisations")) {
            if (orgId.toString().equals(org.get("id").asText())) {
                return org.get("role").asText();
            }
        }
        return null;
    }

    @Test
    void singleBranchSeededUsersGetWorkshopV2Tokens() {
        for (String email : List.of("admin.a@truereport.test", "tech.a@truereport.test")) {
            JsonNode login = login(email, TestCredentials.devSeedPassword());
            Jwt jwt = claims(login);
            assertEquals("WORKSHOP", jwt.getClaimAsString("scope"), email);
            assertNotNull(jwt.getClaimAsString("wid"), email);
            assertNotNull(jwt.getClaimAsString("oid"), email);
            assertEquals("access", jwt.getClaimAsString("purpose"));
            // Old shape intact + additive fields mirror the token.
            assertEquals("Bearer", login.get("tokenType").asText());
            assertNotNull(login.get("refreshToken").asText());
            assertTrue(login.get("memberships").size() >= 1, login.toString());
            assertEquals("WORKSHOP", login.get("scope").asText());
            assertEquals(jwt.getClaimAsString("wid"), login.get("activeWorkshopId").asText());
            assertEquals(jwt.getClaimAsString("oid"), login.get("activeOrganisationId").asText());
            assertEquals(1, login.get("organisations").size(), login.toString());
            assertEquals(jwt.getClaimAsString("oid"),
                    login.get("organisations").get(0).get("id").asText());
            JsonNode membership = login.get("memberships").get(0);
            assertEquals(jwt.getClaimAsString("oid"), membership.get("organisationId").asText(), email);
            assertNotNull(membership.get("organisationName").asText());
        }
    }

    @Test
    void legacyWidOnlyTokenIsDualAcceptedAndRevokedSessionFails() {
        JsonNode login = login("admin.a@truereport.test", TestCredentials.devSeedPassword());
        Jwt jwt = claims(login);
        UUID userId = UUID.fromString(jwt.getClaimAsString("uid"));
        UUID workshopId = UUID.fromString(jwt.getClaimAsString("wid"));
        UUID sessionId = UUID.fromString(jwt.getClaimAsString("sid"));

        // Hand-issued legacy-shape token (no scope/oid claims) via the 5-arg compat.
        String legacy = jwtService.issueAccess(userId, jwt.getSubject(),
                jwt.getClaimAsString("role"), workshopId, sessionId);
        HttpResult me = call("GET", "/api/v1/auth/me", legacy, null);
        assertEquals(200, me.status(), me.raw());
        assertEquals("WORKSHOP", me.body().get("scope").asText());

        jdbc.update("UPDATE refresh_tokens SET revoked_at = UTC_TIMESTAMP(6) "
                + "WHERE HEX(id) = REPLACE(UPPER(?), '-', '')", sessionId.toString());
        assertEquals(401, call("GET", "/api/v1/auth/me", legacy, null).status());
        assertEquals(401, call("GET", "/api/v1/auth/me", login.get("accessToken").asText(), null).status());
    }

    @Test
    void multiOrgUserOrgLoginSelectFlowAndRefreshPreservesSelection() {
        Organisation org1 = fixtureOrg("one");
        Organisation org2 = fixtureOrg("two");
        Workshop w1a = fixtureWorkshop(org1, "1a");
        Workshop w1b = fixtureWorkshop(org1, "1b");
        Workshop w2a = fixtureWorkshop(org2, "2a");
        User user = fixtureUser("multi");
        branchMember(w1a.getId(), user.getId(), WorkshopRole.WORKSHOP_ADMIN, true);
        orgMember(org1.getId(), user.getId(), "ORG_ADMIN");
        OrganisationMembership area = orgMember(org2.getId(), user.getId(), "AREA_MANAGER");
        assignBranch(area, w2a.getId());

        JsonNode login = login(user.getEmail(), PASSWORD);
        Jwt jwt = claims(login);
        assertEquals("ORG", jwt.getClaimAsString("scope"));
        assertNull(jwt.getClaimAsString("wid"), "ORG scope must not carry wid");
        assertNull(jwt.getClaimAsString("oid"), "multi-org login has no single oid");
        assertEquals("ORG_ADMIN", jwt.getClaimAsString("role"),
                "oid=null role = highest-privilege org role");
        assertEquals("ORG", login.get("scope").asText());
        assertTrue(isAbsentOrNull(login, "activeWorkshopId"), login.toString());
        assertTrue(isAbsentOrNull(login, "activeOrganisationId"), login.toString());
        assertEquals(2, login.get("organisations").size(), login.toString());
        assertEquals("ORG_ADMIN", roleForOrg(login, org1.getId()));
        assertEquals("AREA_MANAGER", roleForOrg(login, org2.getId()));

        String orgToken = login.get("accessToken").asText();
        // §G.2: ORG-scope token rejected on branch routes (matcher 403 in M1-03).
        assertEquals(403, call("GET", "/api/v1/workshop/jobs", orgToken, null).status());

        // Select organisation -> ORG token pinned to that org + its org role.
        HttpResult selectedOrg = call("POST", "/api/v1/auth/select-organisation", orgToken,
                Map.of("organisationId", org1.getId().toString()));
        assertEquals(200, selectedOrg.status(), selectedOrg.raw());
        Jwt orgJwt = claims(selectedOrg.body());
        assertEquals("ORG", orgJwt.getClaimAsString("scope"));
        assertEquals(org1.getId().toString(), orgJwt.getClaimAsString("oid"));
        assertEquals("ORG_ADMIN", orgJwt.getClaimAsString("role"));
        assertNull(orgJwt.getClaimAsString("wid"));

        // The pre-select access token now fails stored-selection consistency.
        assertEquals(401, call("GET", "/api/v1/auth/me", orgToken, null).status());

        // Refresh (original raw token, same family) preserves the ORG selection
        // persisted by select-organisation.
        HttpResult refreshed = call("POST", "/api/v1/auth/refresh", null,
                Map.of("refreshToken", login.get("refreshToken").asText()));
        assertEquals(200, refreshed.status(), refreshed.raw());
        Jwt refreshedJwt = claims(refreshed.body());
        assertEquals("ORG", refreshedJwt.getClaimAsString("scope"));
        assertEquals(org1.getId().toString(), refreshedJwt.getClaimAsString("oid"));
        String refreshedToken = refreshed.body().get("accessToken").asText();

        // Select a workshop covered only by the org role -> WORKSHOP token, org role.
        HttpResult selectedWs = call("POST", "/api/v1/auth/select-workshop", refreshedToken,
                Map.of("workshopId", w1b.getId().toString()));
        assertEquals(200, selectedWs.status(), selectedWs.raw());
        Jwt wsJwt = claims(selectedWs.body());
        assertEquals("WORKSHOP", wsJwt.getClaimAsString("scope"));
        assertEquals(w1b.getId().toString(), wsJwt.getClaimAsString("wid"));
        assertEquals(org1.getId().toString(), wsJwt.getClaimAsString("oid"));
        assertEquals("ORG_ADMIN", wsJwt.getClaimAsString("role"));
        String workshopToken = selectedWs.body().get("accessToken").asText();

        // Refresh preserves the WORKSHOP selection too.
        HttpResult refreshedWs = call("POST", "/api/v1/auth/refresh", null,
                Map.of("refreshToken", refreshed.body().get("refreshToken").asText()));
        assertEquals(200, refreshedWs.status(), refreshedWs.raw());
        assertEquals("WORKSHOP", claims(refreshedWs.body()).getClaimAsString("scope"));
        assertEquals(w1b.getId().toString(), claims(refreshedWs.body()).getClaimAsString("wid"));
        workshopToken = refreshedWs.body().get("accessToken").asText();

        // Org mismatch -> neutral 404; non-member org -> neutral 404.
        HttpResult mismatch = call("POST", "/api/v1/auth/select-workshop", workshopToken,
                Map.of("workshopId", w1a.getId().toString(), "organisationId", org2.getId().toString()));
        assertEquals(404, mismatch.status(), mismatch.raw());
        assertTrue(mismatch.raw().contains("WORKSHOP_NOT_FOUND"), mismatch.raw());
        Organisation org3 = fixtureOrg("three");
        HttpResult foreignOrg = call("POST", "/api/v1/auth/select-organisation", workshopToken,
                Map.of("organisationId", org3.getId().toString()));
        assertEquals(404, foreignOrg.status(), foreignOrg.raw());
        assertTrue(foreignOrg.raw().contains("ORGANISATION_NOT_FOUND"), foreignOrg.raw());
    }

    @Test
    void areaManagerUnassignedBranchIs404AndSingleAssignmentAutoSelects() {
        Organisation org = fixtureOrg("area");
        Workshop assigned = fixtureWorkshop(org, "assigned");
        Workshop unassigned = fixtureWorkshop(org, "unassigned");
        User user = fixtureUser("area");
        OrganisationMembership area = orgMember(org.getId(), user.getId(), "AREA_MANAGER");
        assignBranch(area, assigned.getId());

        // Exactly one accessible branch (via assignment) -> WORKSHOP auto-select.
        JsonNode login = login(user.getEmail(), PASSWORD);
        Jwt jwt = claims(login);
        assertEquals("WORKSHOP", jwt.getClaimAsString("scope"));
        assertEquals(assigned.getId().toString(), jwt.getClaimAsString("wid"));
        assertEquals(org.getId().toString(), jwt.getClaimAsString("oid"));
        assertEquals("AREA_MANAGER", jwt.getClaimAsString("role"));

        HttpResult denied = call("POST", "/api/v1/auth/select-workshop",
                login.get("accessToken").asText(),
                Map.of("workshopId", unassigned.getId().toString()));
        assertEquals(404, denied.status(), denied.raw());
        assertTrue(denied.raw().contains("WORKSHOP_NOT_FOUND"), denied.raw());

        HttpResult allowed = call("POST", "/api/v1/auth/select-workshop",
                login.get("accessToken").asText(),
                Map.of("workshopId", assigned.getId().toString()));
        assertEquals(200, allowed.status(), allowed.raw());
        assertEquals("AREA_MANAGER", claims(allowed.body()).getClaimAsString("role"));
    }

    @Test
    void suspendedOrgBlocksSelectAndExistingTokenButPublicLinkLives() throws Exception {
        Organisation org = fixtureOrg("susp");
        Organisation other = fixtureOrg("susp-other");
        Workshop workshop = fixtureWorkshop(org, "susp");
        Workshop otherWorkshop = fixtureWorkshop(other, "susp-other");
        User user = fixtureUser("susp");
        branchMember(workshop.getId(), user.getId(), WorkshopRole.WORKSHOP_ADMIN, true);

        JsonNode workshopLogin = login(user.getEmail(), PASSWORD);
        String workshopToken = workshopLogin.get("accessToken").asText();
        assertEquals("WORKSHOP", claims(workshopLogin).getClaimAsString("scope"));

        // Public report link in the soon-suspended org (PublicLinkGoneTest pattern).
        String jobId = insertJob(workshop.getId().toString(), org.getId().toString(), "PUBLISHED");
        String versionId = jobs.latestReportVersion(jobId).orElseThrow().id();
        String publicToken = tokens.newToken();
        String linkId = jobs.insertLink(jobId, versionId, tokens.hash(publicToken),
                tokens.encrypt(publicToken), true);
        assertEquals(200, call("GET", "/r/" + publicToken, null, null).status());

        // Second branch in an active org -> login becomes ORG (oid null, 2 orgs).
        branchMember(otherWorkshop.getId(), user.getId(), WorkshopRole.WORKSHOP_ADMIN, false);
        JsonNode orgLogin = login(user.getEmail(), PASSWORD);
        assertEquals("ORG", claims(orgLogin).getClaimAsString("scope"));
        String orgToken = orgLogin.get("accessToken").asText();

        Organisation suspended = organisations.findById(org.getId()).orElseThrow();
        suspended.setStatus("DISABLED");
        organisations.save(suspended);

        // Existing WORKSHOP token fails per-request; public link unaffected (decision #9).
        HttpResult meAfter = call("GET", "/api/v1/auth/me", workshopToken, null);
        assertEquals(401, meAfter.status(), meAfter.raw());
        assertEquals(200, call("GET", "/r/" + publicToken, null, null).status());

        // Select into the suspended org/branch -> 403 ORG_SUSPENDED from a valid token.
        HttpResult selectOrg = call("POST", "/api/v1/auth/select-organisation", orgToken,
                Map.of("organisationId", org.getId().toString()));
        assertEquals(403, selectOrg.status(), selectOrg.raw());
        assertTrue(selectOrg.raw().contains("ORG_SUSPENDED"), selectOrg.raw());
        HttpResult selectWs = call("POST", "/api/v1/auth/select-workshop", orgToken,
                Map.of("workshopId", workshop.getId().toString()));
        assertEquals(403, selectWs.status(), selectWs.raw());
        assertTrue(selectWs.raw().contains("ORG_SUSPENDED"), selectWs.raw());
        jdbc.update("DELETE FROM platform_public_links WHERE id = ?", linkId);
    }

    @Test
    void meCarriesAdditiveFieldsAndMembershipOrgFields() {
        Organisation org = fixtureOrg("me");
        Workshop workshop = fixtureWorkshop(org, "me");
        User user = fixtureUser("me");
        branchMember(workshop.getId(), user.getId(), WorkshopRole.WORKSHOP_ADMIN, true);
        orgMember(org.getId(), user.getId(), "ORG_OWNER");

        JsonNode login = login(user.getEmail(), PASSWORD);
        HttpResult me = call("GET", "/api/v1/auth/me", login.get("accessToken").asText(), null);
        assertEquals(200, me.status(), me.raw());
        JsonNode body = me.body();
        // Old fields intact.
        assertEquals(user.getEmail(), body.get("user").get("email").asText());
        assertEquals(workshop.getId().toString(),
                body.get("memberships").get(0).get("workshopId").asText());
        assertEquals("WORKSHOP_ADMIN", body.get("memberships").get(0).get("role").asText());
        // Additive fields.
        assertEquals("WORKSHOP", body.get("scope").asText());
        assertEquals(org.getId().toString(), body.get("activeOrganisationId").asText());
        assertEquals(workshop.getId().toString(), body.get("activeWorkshopId").asText());
        assertEquals(1, body.get("organisations").size());
        assertEquals("ORG_OWNER", body.get("organisations").get(0).get("role").asText());
        JsonNode membership = body.get("memberships").get(0);
        assertEquals(org.getId().toString(), membership.get("organisationId").asText());
        assertEquals(org.getName(), membership.get("organisationName").asText());
        assertEquals("ORG_OWNER", membership.get("orgRole").asText());
        assertEquals(List.of(org.getId().toString()), organisationIds(body));
    }

    @Test
    void crossBranchTechnicianJobAccessIs404() throws Exception {
        Organisation org = fixtureOrg("cross");
        Workshop workshop = fixtureWorkshop(org, "cross");
        String jobId = insertJob(workshop.getId().toString(), org.getId().toString(), "CREATED");

        JsonNode techLogin = login("tech.a@truereport.test", TestCredentials.devSeedPassword());
        HttpResult result = call("GET", "/api/v1/technician/jobs/" + jobId,
                techLogin.get("accessToken").asText(), null);
        assertEquals(404, result.status(), result.raw());
    }

    @Test
    void currentUserCompatConstructorAndHelpers() {
        UUID workshopId = UUID.randomUUID();
        CurrentUser tech = new CurrentUser(UUID.randomUUID(), "t@test", "TECHNICIAN", workshopId, null);
        assertEquals("WORKSHOP", tech.scope());
        assertNull(tech.organisationId());
        assertNull(tech.orgRole());
        assertEquals(java.util.Set.of(workshopId), tech.authorisedBranchIds());
        tech.requireBranch(workshopId);
        ApiException denied = assertThrows(ApiException.class,
                () -> tech.requireBranch(UUID.randomUUID()));
        assertEquals(404, denied.status().value());

        CurrentUser platform = new CurrentUser(UUID.randomUUID(), "p@test", "PLATFORM_ADMIN", null, null);
        assertEquals("PLATFORM", platform.scope());
        assertTrue(platform.authorisedBranchIds().isEmpty());
        assertThrows(ApiException.class, platform::requireOrg);
    }

    private static boolean isAbsentOrNull(JsonNode node, String field) {
        JsonNode value = node.get(field);
        return value == null || value.isNull();
    }

    private String insertJob(String workshopId, String organisationId, String status) throws Exception {
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String job = UUID.randomUUID().toString();
        boolean published = "PUBLISHED".equals(status);
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, consent_granted,
                 created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), ?)
                """,
                job,
                workshopId,
                "M103-" + job.substring(0, 8),
                published ? "PUBLISHED" : "ASSIGNED",
                published ? "APPROVED" : "NOT_SUBMITTED",
                published ? "PUBLISHED" : "UNPUBLISHED",
                templateVersion,
                UUID.randomUUID().toString(),
                pii.encrypt("M103 Owner"),
                pii.encrypt("+971500000099"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString(),
                organisationId);
        jobs.insertReportVersion(job, 1, MINIMAL_SNAPSHOT, tokens.hash(MINIMAL_SNAPSHOT),
                UUID.randomUUID().toString());
        jobIds.add(job);
        return job;
    }

    private static final String MINIMAL_SNAPSHOT = """
            {"reportNumber":"M103-1","reportVersion":1,"language":"en",
             "finalizedAt":"2026-01-01T00:00:00Z","publishedAt":"2026-01-01T00:00:00Z",
             "vehicle":{"make":"Toyota","model":"Yaris","year":2022,"vinMasked":"****3456",
                        "odometerValue":100,"odometerUnit":"KM","vehicleType":"CAR",
                        "transmission":"AUTOMATIC","fuelType":"PETROL"},
             "inspection":{"scope":"FULL","templateVersionNo":1,"dateTime":"2026-01-01T00:00:00Z"},
             "workshop":{"name":"M103 Workshop","branch":null},
             "technician":{"displayName":"M103 Technician"},
             "coverage":{"total":0,"applicable":0,"completed":0,"notApplicable":0,
                         "notChecked":0,"couldNotVerify":0},
             "summary":{"findingsCount":0,"safetyCriticalCount":0,"passedCount":0,
                        "coveragePercent":100.0},
             "keyFindings":[],"categories":[],"notChecked":[],"limitations":[]}
            """;

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    jdbc.update("DELETE FROM platform_public_links WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_report_versions WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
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
                    jdbc.update("DELETE FROM platform_audit_events "
                            + "WHERE actor_user_id = ? OR entity_id = ?",
                            userId.toString(), userId.toString());
                    jdbc.update("DELETE FROM audit_events "
                            + "WHERE actor_user_id = UNHEX(REPLACE(?, '-', ''))", userId.toString());
                    jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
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
        jobIds.clear();
    }
}
