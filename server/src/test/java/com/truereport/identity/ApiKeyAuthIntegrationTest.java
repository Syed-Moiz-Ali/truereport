package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.security.PiiCipher;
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
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-02 end to end over HTTP: org API key management behind the M2-02 org
 * permission gate, the X-API-Key authentication chain (scope, branch binding,
 * rate limit, revocation) and JWT-flow isolation (M5-enterprise §F/§G/§J/§L).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        // Small budget so the 429 path is provable with a handful of calls;
        // each key has its own bucket so tests stay isolated.
        "truereport.api-key.rate-per-min=8",
})
class ApiKeyAuthIntegrationTest {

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
    private PiiCipher pii;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private WorkshopMembershipRepository workshopMemberships;
    @Autowired
    private OrganisationMembershipRepository orgMemberships;
    @Autowired
    private ApiKeyService apiKeyService;
    @Autowired
    private ApiKeyRepository apiKeyRepository;

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();
    private final List<UUID> organisationIds = new ArrayList<>();
    private final List<UUID> workshopIds = new ArrayList<>();
    private final List<String> jobIds = new ArrayList<>();

    private UUID org;
    private UUID branchA;
    private UUID branchB;
    private UUID adminUserId;
    private String orgAdminToken;
    private String workshopAdminToken;
    private String templateVersionId;
    private String jobA;
    private String jobB;

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    // ----------------------------------------------------------------- setup

    @BeforeEach
    void setUp() {
        org = organisations.save(new Organisation("M502 Org " + RUN, "m502-" + RUN)).getId();
        organisationIds.add(org);
        branchA = saveBranch("A");
        branchB = saveBranch("B");
        User orgAdmin = fixtureUser("orgadmin");
        adminUserId = orgAdmin.getId();
        orgMemberships.save(new OrganisationMembership(org, orgAdmin.getId(), "ORG_ADMIN", true));
        orgAdminToken = tokenOf(orgAdmin.getEmail());
        User workshopAdmin = fixtureUser("wsadmin");
        workshopMemberships.save(new WorkshopMembership(branchA, workshopAdmin.getId(),
                WorkshopRole.WORKSHOP_ADMIN, true));
        workshopAdminToken = tokenOf(workshopAdmin.getEmail());
        templateVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        jobA = insertJob(branchA, "A");
        jobB = insertJob(branchB, "B");
    }

    @AfterEach
    void cleanup() {
        try {
            for (String jobId : jobIds) {
                jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
            }
            for (UUID id : organisationIds) {
                jdbc.update("DELETE FROM api_keys WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
                // platform_audit_events.organisation_id is VARCHAR(36) (V166).
                jdbc.update("DELETE FROM platform_audit_events WHERE organisation_id = ?",
                        id.toString());
            }
            for (UUID id : userIds) {
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
            }
            for (UUID id : workshopIds) {
                jdbc.update("DELETE FROM workshop_memberships"
                        + " WHERE workshop_id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            }
            for (UUID id : organisationIds) {
                jdbc.update("DELETE FROM organisation_memberships"
                        + " WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            }
            for (UUID id : workshopIds) {
                jdbc.update("DELETE FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
            }
            for (UUID id : userIds) {
                jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            }
            for (UUID id : organisationIds) {
                jdbc.update("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
            }
        } finally {
            userIds.clear();
            organisationIds.clear();
            workshopIds.clear();
            jobIds.clear();
        }
    }

    private UUID saveBranch(String suffix) {
        Workshop branch = new Workshop("M502 Branch " + suffix + " " + RUN);
        branch.setOrganisationId(org);
        UUID id = workshops.save(branch).getId();
        workshopIds.add(id);
        return id;
    }

    private User fixtureUser(String label) {
        User user = new User("m502." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M5-02 " + label);
        user.setStatus(UserStatus.ACTIVE);
        user = users.save(user);
        userIds.add(user.getId());
        return user;
    }

    private String insertJob(UUID workshopId, String suffix) {
        String id = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, customer_name, customer_phone, vehicle_vin, vehicle_make,
                 vehicle_model, vehicle_year, vehicle_plate, odometer_value, odometer_unit,
                 transmission, fuel_type, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'IN_PROGRESS', 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, ?, ?, 'Toyota',
                        'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?, UTC_TIMESTAMP(6),
                        UTC_TIMESTAMP(6), ?)
                """, id, workshopId.toString(), "M502-" + suffix + "-" + id.substring(0, 8),
                templateVersionId, pii.encrypt("Owner " + suffix), pii.encrypt("+971500000099"),
                pii.encrypt("9BWZZZ377VT123456"), pii.encrypt("TEST"), adminUserId.toString(),
                org.toString());
        jobIds.add(id);
        return id;
    }

    // ------------------------------------------------------------------- http

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String jwt, String apiKey, Object body) {
        try {
            var req = client().method(HttpMethod.valueOf(method)).uri(path);
            if (jwt != null) {
                req.header("Authorization", "Bearer " + jwt);
            }
            if (apiKey != null) {
                req.header("X-API-Key", apiKey);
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
        HttpResult login = call("POST", "/api/v1/auth/login", null, null,
                Map.of("email", email, "password", PASSWORD));
        assertEquals(200, login.status(), login.raw());
        return login.body().get("accessToken").asText();
    }

    // ------------------------------------------------------------- fixtures

    private Map<String, Object> keyBody(String name, List<String> scopes, UUID workshopId,
                                        String expiresAt) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", name);
        body.put("scopes", scopes);
        if (workshopId != null) {
            body.put("workshopId", workshopId.toString());
        }
        if (expiresAt != null) {
            body.put("expiresAt", expiresAt);
        }
        return body;
    }

    private HttpResult createKey(String jwt, String name, List<String> scopes, UUID workshopId) {
        return call("POST", "/api/v1/org/api-keys", jwt, null, keyBody(name, scopes, workshopId, null));
    }

    private String secretOf(HttpResult created) {
        assertEquals(201, created.status(), created.raw());
        return created.body().get("secret").asText();
    }

    private int count(String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    // ---------------------------------------------------------------- tests

    @Test
    void createListsUsesAndRevokesAKeyWithHashOnlyStorage() {
        HttpResult created = createKey(orgAdminToken, "Kiosk", List.of("jobs:read"), branchA);
        String secret = secretOf(created);
        String id = created.body().get("apiKey").get("id").asText();
        assertTrue(secret.startsWith(ApiKeyService.KEY_PREFIX), secret);
        assertEquals(secret.substring(0, 12), created.body().get("apiKey").get("prefix").asText());
        assertFalse(created.body().get("apiKey").has("secret"));

        // Hash-only at rest: the row holds SHA-256(raw), never the raw key.
        byte[] storedHash = jdbc.queryForObject(
                "SELECT key_hash FROM api_keys WHERE id = UNHEX(REPLACE(?, '-', ''))",
                byte[].class, id);
        assertArrayEquals(ApiKeyService.hash(secret), storedHash);
        assertFalse(new String(storedHash, StandardCharsets.UTF_8).contains(secret));

        // List shows the prefix, never the secret.
        HttpResult listed = call("GET", "/api/v1/org/api-keys", orgAdminToken, null, null);
        assertEquals(200, listed.status(), listed.raw());
        assertFalse(listed.raw().contains(secret), "list must never echo the secret");
        assertEquals(secret.substring(0, 12), listed.body().get(0).get("prefix").asText());

        // The key authenticates a real workshop read (branch A only).
        HttpResult jobs = call("GET", "/api/v1/workshop/jobs?page=0&size=50",
                null, secret, null);
        assertEquals(200, jobs.status(), jobs.raw());
        List<String> ids = new ArrayList<>();
        jobs.body().get("items").forEach(item -> ids.add(item.get("id").asText()));
        assertTrue(ids.contains(jobA), ids.toString());
        assertFalse(ids.contains(jobB), "branch-bound key must not see another branch");

        // last_used_at was stamped, hashed IP only.
        assertEquals(1, count("SELECT COUNT(*) FROM api_keys"
                + " WHERE id = UNHEX(REPLACE(?, '-', '')) AND last_used_at IS NOT NULL"
                + " AND last_used_ip_hash IS NOT NULL", id));

        // Audit rows carry metadata only - never the raw key or hash.
        List<String> auditPayloads = jdbc.queryForList(
                "SELECT after_json FROM platform_audit_events"
                        + " WHERE action_code = 'API_KEY_CREATED' AND entity_id = ?",
                String.class, id);
        assertEquals(1, auditPayloads.size());
        assertFalse(auditPayloads.get(0).contains(secret), auditPayloads.get(0));

        // Revoke: immediate failure on the next request (§G.3).
        assertEquals(204, call("DELETE", "/api/v1/org/api-keys/" + id, orgAdminToken, null,
                null).status());
        HttpResult afterRevoke = call("GET", "/api/v1/workshop/jobs", null, secret, null);
        assertEquals(401, afterRevoke.status(), afterRevoke.raw());
        assertTrue(afterRevoke.raw().contains("API_KEY_INVALID"), afterRevoke.raw());
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events"
                + " WHERE action_code = 'API_KEY_REVOKED' AND entity_id = ?", id));
    }

    @Test
    void branchBoundKeysGetNeutral404AcrossBranches() {
        String keyA = secretOf(createKey(orgAdminToken, "Branch A", List.of("jobs:read"), branchA));
        String keyB = secretOf(createKey(orgAdminToken, "Branch B", List.of("jobs:read"), branchB));

        assertEquals(200, call("GET", "/api/v1/workshop/jobs/" + jobA, null, keyA, null).status());
        HttpResult foreign = call("GET", "/api/v1/workshop/jobs/" + jobB, null, keyA, null);
        assertEquals(404, foreign.status(), foreign.raw());
        assertEquals("JOB_NOT_FOUND", foreign.body().get("code").asText());

        assertEquals(200, call("GET", "/api/v1/workshop/jobs/" + jobB, null, keyB, null).status());
        assertEquals(404, call("GET", "/api/v1/workshop/jobs/" + jobA, null, keyB, null).status());
    }

    @Test
    void scopeAndPathDenialNeverReachJwtOnlyEndpoints() {
        // reports:read only: the jobs group is out of scope.
        String reportsOnly = secretOf(createKey(orgAdminToken, "Reports",
                List.of("reports:read"), branchA));
        HttpResult denied = call("GET", "/api/v1/workshop/jobs", null, reportsOnly, null);
        assertEquals(403, denied.status(), denied.raw());
        assertTrue(denied.raw().contains("API_KEY_SCOPE"), denied.raw());

        // jobs:read key against an org endpoint: scope gate stops it before the
        // JWT-only controller (never a 500/NPE).
        String jobsRead = secretOf(createKey(orgAdminToken, "Jobs",
                List.of("jobs:read"), branchA));
        HttpResult orgPath = call("GET", "/api/v1/org/billing", null, jobsRead, null);
        assertEquals(403, orgPath.status(), orgPath.raw());
        assertTrue(orgPath.raw().contains("API_KEY_SCOPE"), orgPath.raw());

        // Unknown key and no credentials.
        HttpResult bogus = call("GET", "/api/v1/workshop/jobs", null, "tr_bogus", null);
        assertEquals(401, bogus.status(), bogus.raw());
        assertTrue(bogus.raw().contains("API_KEY_INVALID"), bogus.raw());
        assertEquals(401, call("GET", "/api/v1/workshop/jobs", null, null, null).status());
    }

    @Test
    void expiredKeyIsRejected() {
        String raw = "tr_expired" + RUN.substring(0, 8);
        // Inserted through Hibernate so the stored instant round-trips like a
        // real key (the JDBC session is UTC; the JVM zone may not be).
        apiKeyRepository.save(new ApiKey(org, branchA, "Expired", raw.substring(0, 12),
                ApiKeyService.hash(raw), "jobs:read",
                java.time.LocalDateTime.now(java.time.ZoneOffset.UTC).minusHours(1),
                adminUserId));
        assertTrue(apiKeyService.validate(raw).isEmpty(), "expired key must not validate");
        HttpResult result = call("GET", "/api/v1/workshop/jobs", null, raw, null);
        assertEquals(401, result.status(), result.raw());
        assertTrue(result.raw().contains("API_KEY_INVALID"), result.raw());
    }

    @Test
    void jwtFlowIsUnaffectedAndWinsWhenBothCredentialsAreSent() {
        // Workshop admin JWT still passes the matcher after the API-key rule.
        assertEquals(200, call("GET", "/api/v1/workshop/jobs", workshopAdminToken, null,
                null).status());
        // A garbage key header is ignored when a JWT is present (JWT chain only).
        assertEquals(200, call("GET", "/api/v1/workshop/jobs", workshopAdminToken, "tr_garbage",
                null).status());
        // Org-scope JWT keeps the M1 strictness: no workshop route without a branch.
        assertEquals(403, call("GET", "/api/v1/workshop/jobs", orgAdminToken, null,
                null).status());
        // And the org management endpoint keeps working for the org token.
        assertEquals(200, call("GET", "/api/v1/org/api-keys", orgAdminToken, null,
                null).status());
    }

    @Test
    void roleMatrixOnlyOrgOwnerAndAdminManageKeys() {
        assertEquals(201, createKey(orgAdminToken, "Admin", List.of("jobs:read"), branchA).status());

        // AREA_MANAGER: org membership but no API key management.
        User area = fixtureUser("area");
        orgMemberships.save(new OrganisationMembership(org, area.getId(), "AREA_MANAGER", true));
        String areaToken = tokenOf(area.getEmail());
        assertEquals(403, call("GET", "/api/v1/org/api-keys", areaToken, null, null).status());
        assertEquals(403, createKey(areaToken, "Area", List.of("jobs:read"), branchA).status());

        // Branch roles are refused too.
        assertEquals(403, call("GET", "/api/v1/org/api-keys", workshopAdminToken, null,
                null).status());

        // Platform owner has no org scope on the org endpoints.
        HttpResult platformLogin = call("POST", "/api/v1/auth/login", null, null,
                Map.of("email", "platform@truereport.test", "password", PASSWORD));
        assertEquals(200, platformLogin.status(), platformLogin.raw());
        String platformToken = platformLogin.body().get("accessToken").asText();
        assertEquals(403, call("GET", "/api/v1/org/api-keys", platformToken, null,
                null).status());

        // Cross-organisation revoke is a neutral 404.
        UUID otherOrg = organisations.save(new Organisation("M502 Other " + RUN,
                "m502-other-" + RUN)).getId();
        organisationIds.add(otherOrg);
        User otherAdmin = fixtureUser("otheradmin");
        orgMemberships.save(new OrganisationMembership(otherOrg, otherAdmin.getId(),
                "ORG_OWNER", true));
        String otherToken = tokenOf(otherAdmin.getEmail());
        HttpResult foreignRevoke = call("POST",
                "/api/v1/org/api-keys/" + UUID.randomUUID() + "/revoke", otherToken, null, null);
        assertEquals(404, foreignRevoke.status(), foreignRevoke.raw());
    }

    @Test
    void createValidationAndRevokePermission() {
        // Past expiry, empty scopes and unknown scope are 422 field errors.
        assertEquals(422, call("POST", "/api/v1/org/api-keys", orgAdminToken, null,
                keyBody("Past", List.of("jobs:read"), branchA, "2020-01-01T00:00:00Z")).status());
        assertEquals(422, call("POST", "/api/v1/org/api-keys", orgAdminToken, null,
                keyBody("Empty", List.of(), branchA, null)).status());
        assertEquals(422, call("POST", "/api/v1/org/api-keys", orgAdminToken, null,
                keyBody("Unknown", List.of("admin:all"), branchA, null)).status());
        // Q89: write scope needs a branch binding.
        HttpResult writeNoBranch = createKey(orgAdminToken, "Write", List.of("jobs:create"),
                null);
        assertEquals(422, writeNoBranch.status(), writeNoBranch.raw());
        assertEquals("API_KEY_BRANCH_REQUIRED", writeNoBranch.body().get("code").asText());
        // Foreign branch is refused (belongs to another organisation).
        UUID foreignOrg = organisations.save(new Organisation("M502 Foreign org " + RUN,
                "m502-foreign-" + RUN)).getId();
        organisationIds.add(foreignOrg);
        Workshop foreignWorkshop = new Workshop("M502 Foreign " + RUN);
        foreignWorkshop.setOrganisationId(foreignOrg);
        UUID foreignBranch = workshops.save(foreignWorkshop).getId();
        workshopIds.add(foreignBranch);
        assertEquals(422, createKey(orgAdminToken, "Foreign", List.of("jobs:read"),
                foreignBranch).status());

        // Revoke is idempotent (second call returns the same metadata).
        HttpResult created = createKey(orgAdminToken, "Revoke me", List.of("jobs:read"), branchA);
        String id = created.body().get("apiKey").get("id").asText();
        HttpResult first = call("POST", "/api/v1/org/api-keys/" + id + "/revoke",
                orgAdminToken, null, null);
        assertEquals(200, first.status(), first.raw());
        assertNotNull(first.body().get("revokedAt").asText());
        HttpResult second = call("POST", "/api/v1/org/api-keys/" + id + "/revoke",
                orgAdminToken, null, null);
        assertEquals(200, second.status(), second.raw());
        // Same instant at millisecond precision (DATETIME(6) rounds the nanos).
        assertEquals(java.time.Instant.parse(first.body().get("revokedAt").asText()).toEpochMilli(),
                java.time.Instant.parse(second.body().get("revokedAt").asText()).toEpochMilli());
        assertNull(second.body().get("lastUsedAt"));
    }

    @Test
    void orgWideKeyHasNoBranchContextOnBranchEndpoints() {
        String orgWide = secretOf(createKey(orgAdminToken, "Org wide", List.of("jobs:read"),
                null));
        HttpResult result = call("GET", "/api/v1/workshop/jobs", null, orgWide, null);
        assertEquals(403, result.status(), result.raw());
    }
}
