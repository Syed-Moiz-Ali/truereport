package com.truereport.tenancy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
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
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M1-05: POST /api/v1/platform/organisations is atomic across organisation,
 * first branch, owner memberships and audit; idempotent on replay; and keeps
 * every documented failure side-effect free (422 validation, 409 taken email,
 * 403 non-OWNER platform token).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class OrganisationCreateIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = "Truereport#Test123";
    private static final String ENDPOINT = "POST /api/v1/platform/organisations";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private UserRepository users;
    @Autowired
    private PasswordEncoder passwordEncoder;

    @LocalServerPort
    private int port;

    private final List<UUID> createdOrgIds = new ArrayList<>();
    private final List<UUID> createdWorkshopIds = new ArrayList<>();
    private final List<UUID> createdUserIds = new ArrayList<>();

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String token, Object body,
                            String idempotencyKey) {
        try {
            var req = client().method(HttpMethod.valueOf(method)).uri(path);
            if (token != null) {
                req.header("Authorization", "Bearer " + token);
            }
            if (idempotencyKey != null) {
                req.header("Idempotency-Key", idempotencyKey);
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
        HttpResult login = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()), null);
        assertEquals(200, login.status(), login.raw());
        return login.body().get("accessToken").asText();
    }

    private String ownerEmail(String label) {
        return "m105." + label + "." + RUN + "@truereport.test";
    }

    private Map<String, Object> body(String name, String slug, String timezone,
                                     String ownerEmail, String branchName, String password) {
        Map<String, Object> organisation = new LinkedHashMap<>();
        organisation.put("name", name);
        if (slug != null) {
            organisation.put("slug", slug);
        }
        if (timezone != null) {
            organisation.put("timezone", timezone);
        }
        organisation.put("contactEmail", "contact-" + RUN + "@truereport.test");
        Map<String, Object> owner = new LinkedHashMap<>();
        owner.put("email", ownerEmail);
        owner.put("displayName", "M1-05 Owner");
        if (password != null) {
            owner.put("temporaryPassword", password);
        }
        return Map.of("organisation", organisation,
                "branch", Map.of("name", branchName),
                "owner", owner);
    }

    private HttpResult create(String token, String key, Map<String, Object> body) {
        return call("POST", "/api/v1/platform/organisations", token, body, key);
    }

    private void track(HttpResult result) {
        JsonNode body = result.body();
        if (result.status() != 201 || body == null) {
            return;
        }
        createdOrgIds.add(UUID.fromString(body.get("organisation").get("id").asText()));
        createdWorkshopIds.add(UUID.fromString(body.get("branch").get("id").asText()));
    }

    private int count(String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    private int organisationsByName(String name) {
        return count("SELECT COUNT(*) FROM organisations WHERE name = ?", name);
    }

    private int usersByEmail(String email) {
        return count("SELECT COUNT(*) FROM users WHERE email_normalized = ?", email.toLowerCase());
    }

    private int workshopsByName(String name) {
        return count("SELECT COUNT(*) FROM workshops WHERE name = ?", name);
    }

    @AfterEach
    void cleanup() {
        try {
            // FK order: subscription events -> subscriptions -> memberships ->
            // branches (workshops) -> organisations -> users.
            for (UUID orgId : createdOrgIds) {
                jdbc.update("DELETE FROM subscription_events WHERE subscription_id IN "
                        + "(SELECT id FROM subscriptions WHERE organisation_id = UNHEX(REPLACE(?, '-', '')))",
                        orgId.toString());
                jdbc.update("DELETE FROM subscriptions "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString());
                jdbc.update("DELETE FROM organisation_memberships "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString());
            }
            for (UUID workshopId : createdWorkshopIds) {
                jdbc.update("DELETE FROM workshop_memberships "
                        + "WHERE workshop_id = UNHEX(REPLACE(?, '-', ''))", workshopId.toString());
                jdbc.update("DELETE FROM workshops "
                        + "WHERE id = UNHEX(REPLACE(?, '-', ''))", workshopId.toString());
            }
            for (UUID orgId : createdOrgIds) {
                jdbc.update("DELETE FROM organisations "
                        + "WHERE id = UNHEX(REPLACE(?, '-', ''))", orgId.toString());
            }
            for (UUID userId : createdUserIds) {
                jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))",
                        userId.toString());
            }
            jdbc.update("DELETE FROM platform_idempotency_keys WHERE endpoint = ?", ENDPOINT);
        } catch (RuntimeException ignored) {
        } finally {
            createdOrgIds.clear();
            createdWorkshopIds.clear();
            createdUserIds.clear();
        }
    }

    @Test
    void createWithNewOwnerPersistsOrgBranchOwnerAndAudit() {
        String platform = tokenOf("platform@truereport.test");
        String name = "M105 New Owner " + RUN;
        String branchName = "M105 Branch " + RUN;
        String ownerEmail = ownerEmail("new");

        HttpResult created = create(platform, UUID.randomUUID().toString(),
                body(name, null, "Europe/Berlin", ownerEmail, branchName, PASSWORD));
        assertEquals(201, created.status(), created.raw());
        track(created);

        JsonNode organisation = created.body().get("organisation");
        JsonNode branch = created.body().get("branch");
        UUID orgId = UUID.fromString(organisation.get("id").asText());
        UUID branchId = UUID.fromString(branch.get("id").asText());
        UUID ownerMembershipId = UUID.fromString(created.body().get("ownerMembershipId").asText());
        assertEquals(OrganisationSlugs.slugify(name), organisation.get("slug").asText());
        assertEquals("ACTIVE", organisation.get("status").asText());
        assertEquals("Europe/Berlin", organisation.get("timezone").asText());
        assertEquals(branchName, branch.get("name").asText());
        assertEquals("Europe/Berlin", branch.get("timezone").asText());

        // Branch inherits the organisation timezone and points at it.
        assertEquals(1, count("SELECT COUNT(*) FROM workshops WHERE "
                        + "id = UNHEX(REPLACE(?, '-', '')) AND organisation_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND timezone = 'Europe/Berlin'", branchId.toString(), orgId.toString()));

        // M3-01: the org-create hook starts the Starter trial in the same transaction.
        assertEquals(1, count("SELECT COUNT(*) FROM subscriptions WHERE "
                        + "organisation_id = UNHEX(REPLACE(?, '-', '')) AND status = 'TRIALING' "
                        + "AND plan_id = (SELECT id FROM plans WHERE code = 'STARTER') "
                        + "AND trial_ends_at IS NOT NULL AND trial_ends_at = current_period_end",
                orgId.toString()));
        assertEquals(1, count("SELECT COUNT(*) FROM subscription_events se "
                        + "JOIN subscriptions s ON s.id = se.subscription_id "
                        + "WHERE s.organisation_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND se.event_type = 'SUBSCRIPTION_STARTED'", orgId.toString()));

        User owner = users.findByEmailNormalized(ownerEmail).orElseThrow();
        createdUserIds.add(owner.getId());
        assertEquals(UserStatus.ACTIVE, owner.getStatus());
        assertFalse(PASSWORD.equals(owner.getPasswordHash()), "password must be hashed");
        assertTrue(passwordEncoder.matches(PASSWORD, owner.getPasswordHash()));

        // ORG_OWNER primary org membership + WORKSHOP_ADMIN primary branch membership.
        assertEquals(1, count("SELECT COUNT(*) FROM organisation_memberships WHERE "
                        + "id = UNHEX(REPLACE(?, '-', '')) AND organisation_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND user_id = UNHEX(REPLACE(?, '-', '')) AND org_role = 'ORG_OWNER' "
                        + "AND is_primary = TRUE AND status = 'ACTIVE'",
                ownerMembershipId.toString(), orgId.toString(), owner.getId().toString()));
        assertEquals(1, count("SELECT COUNT(*) FROM workshop_memberships WHERE "
                        + "workshop_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND user_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND member_role = 'WORKSHOP_ADMIN' AND is_primary = TRUE AND status = 'ACTIVE'",
                branchId.toString(), owner.getId().toString()));
        // The owner is a manager, never a technician.
        assertEquals(0, count("SELECT COUNT(*) FROM workshop_memberships WHERE "
                        + "workshop_id = UNHEX(REPLACE(?, '-', '')) AND member_role = 'TECHNICIAN'",
                branchId.toString()));

        Map<String, Object> audit = jdbc.queryForMap(
                "SELECT action_code, entity_type, organisation_id, workshop_id, after_json "
                        + "FROM platform_audit_events WHERE entity_id = ?", orgId.toString());
        assertEquals("ORG_CREATED", audit.get("action_code"));
        assertEquals("ORGANISATION", audit.get("entity_type"));
        assertEquals(orgId.toString(), audit.get("organisation_id"));
        assertEquals(branchId.toString(), audit.get("workshop_id"));
        String after = (String) audit.get("after_json");
        assertTrue(after.contains(branchId.toString()), after);
        assertTrue(after.contains(owner.getId().toString()), after);
        assertTrue(after.contains(ownerMembershipId.toString()), after);
    }

    @Test
    void existingUserOwnerGetsMembershipsWithoutDuplicateUser() {
        String platform = tokenOf("platform@truereport.test");
        String existingEmail = "admin.a@truereport.test";
        User existing = users.findByEmailNormalized(existingEmail).orElseThrow();
        String passwordBefore = existing.getPasswordHash();
        int usersBefore = usersByEmail(existingEmail);

        HttpResult created = create(platform, UUID.randomUUID().toString(),
                body("M105 Existing Owner " + RUN, null, null, existingEmail,
                        "M105 Existing Branch " + RUN, PASSWORD));
        assertEquals(201, created.status(), created.raw());
        track(created);
        UUID orgId = UUID.fromString(created.body().get("organisation").get("id").asText());

        assertEquals(usersBefore, usersByEmail(existingEmail), "no duplicate user");
        assertEquals(1, count("SELECT COUNT(*) FROM organisation_memberships WHERE "
                        + "organisation_id = UNHEX(REPLACE(?, '-', '')) "
                        + "AND user_id = UNHEX(REPLACE(?, '-', '')) AND org_role = 'ORG_OWNER'",
                orgId.toString(), existing.getId().toString()));
        // The existing account's password is never reset by this endpoint.
        assertEquals(passwordBefore,
                users.findByEmailNormalized(existingEmail).orElseThrow().getPasswordHash());
    }

    @Test
    void slugCollisionIs422WithSuggestionAndNothingPersisted() {
        String platform = tokenOf("platform@truereport.test");
        String slug = "m105-slug-" + RUN;
        String firstName = "M105 Slug One " + RUN;
        String secondName = "M105 Slug Two " + RUN;
        HttpResult first = create(platform, UUID.randomUUID().toString(),
                body(firstName, slug, null, ownerEmail("slug1"), "M105 Slug Branch " + RUN, PASSWORD));
        assertEquals(201, first.status(), first.raw());
        track(first);

        HttpResult second = create(platform, UUID.randomUUID().toString(),
                body(secondName, slug, null, ownerEmail("slug2"), "M105 Slug Branch Two " + RUN, PASSWORD));
        assertEquals(422, second.status(), second.raw());
        assertEquals("ORGANISATION_VALIDATION_FAILED", second.body().get("code").asText());
        JsonNode issue = second.body().get("errors").get(0);
        assertEquals("organisation.slug", issue.get("field").asText());
        assertEquals("SLUG_TAKEN", issue.get("code").asText());
        assertEquals(slug + "-2", issue.get("detail").asText());
        assertEquals(1, count("SELECT COUNT(*) FROM organisations WHERE slug = ?", slug));
        assertEquals(0, organisationsByName(secondName));
        assertEquals(0, usersByEmail(ownerEmail("slug2")));
    }

    @Test
    void idempotencyReplayReturnsSameResultAndCreatesNothingNew() {
        String platform = tokenOf("platform@truereport.test");
        String key = UUID.randomUUID().toString();
        String name = "M105 Replay " + RUN;
        String ownerEmail = ownerEmail("replay");
        Map<String, Object> payload =
                body(name, null, null, ownerEmail, "M105 Replay Branch " + RUN, PASSWORD);

        HttpResult first = create(platform, key, payload);
        assertEquals(201, first.status(), first.raw());
        track(first);
        UUID orgId = UUID.fromString(first.body().get("organisation").get("id").asText());
        UUID branchId = UUID.fromString(first.body().get("branch").get("id").asText());
        String membershipId = first.body().get("ownerMembershipId").asText();

        HttpResult replay = create(platform, key, payload);
        assertEquals(201, replay.status(), replay.raw());
        assertEquals(orgId.toString(), replay.body().get("organisation").get("id").asText());
        assertEquals(branchId.toString(), replay.body().get("branch").get("id").asText());
        assertEquals(membershipId, replay.body().get("ownerMembershipId").asText());

        assertEquals(1, organisationsByName(name));
        assertEquals(1, count("SELECT COUNT(*) FROM workshops "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString()));
        assertEquals(1, count("SELECT COUNT(*) FROM organisation_memberships "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString()));
        assertEquals(1, count("SELECT COUNT(*) FROM workshop_memberships "
                + "WHERE workshop_id = UNHEX(REPLACE(?, '-', ''))", branchId.toString()));
        assertEquals(1, usersByEmail(ownerEmail));
    }

    @Test
    void invalidPayloadIs422AndNothingPersists() {
        String platform = tokenOf("platform@truereport.test");
        String name = "M105 Invalid " + RUN;

        // Service-level: invalid IANA timezone, with a field issue.
        HttpResult badZone = create(platform, UUID.randomUUID().toString(),
                body(name, null, "Mars/Olympus_Mons", ownerEmail("badzone"),
                        "M105 Invalid Branch " + RUN, PASSWORD));
        assertEquals(422, badZone.status(), badZone.raw());
        assertEquals("ORGANISATION_VALIDATION_FAILED", badZone.body().get("code").asText());
        assertEquals("organisation.timezone", badZone.body().get("errors").get(0).get("field").asText());
        assertEquals("TIMEZONE_INVALID", badZone.body().get("errors").get(0).get("code").asText());

        // Bean validation: blank branch name.
        HttpResult badBranch = create(platform, UUID.randomUUID().toString(),
                body(name, null, null, ownerEmail("badbranch"), " ", PASSWORD));
        assertEquals(422, badBranch.status(), badBranch.raw());

        assertEquals(0, organisationsByName(name));
        assertEquals(0, usersByEmail(ownerEmail("badzone")));
        assertEquals(0, workshopsByName("M105 Invalid Branch " + RUN));
    }

    @Test
    void platformAdminOwnerEmailIs409AndNothingPersists() {
        String platform = tokenOf("platform@truereport.test");
        String name = "M105 Platform Owner " + RUN;
        HttpResult result = create(platform, UUID.randomUUID().toString(),
                body(name, null, null, "platform.b@truereport.test",
                        "M105 Platform Branch " + RUN, PASSWORD));
        assertEquals(409, result.status(), result.raw());
        assertEquals("USER_EMAIL_EXISTS", result.body().get("code").asText());
        assertEquals(0, organisationsByName(name));
        assertEquals(0, workshopsByName("M105 Platform Branch " + RUN));
        assertEquals(0, count("SELECT COUNT(*) FROM organisation_memberships om "
                + "JOIN users u ON u.id = om.user_id WHERE u.email_normalized = ?",
                "platform.b@truereport.test"));
    }

    @Test
    void billingTokenCannotCreate() {
        User billing = new User(ownerEmail("billing"),
                passwordEncoder.encode(TestCredentials.devSeedPassword()), "M1-05 Billing");
        billing.setStatus(UserStatus.ACTIVE);
        billing.setPlatformRole("BILLING");
        billing = users.save(billing);
        createdUserIds.add(billing.getId());
        String token = tokenOf(billing.getEmail());
        assertNotNull(token);

        String name = "M105 Billing " + RUN;
        HttpResult result = create(token, UUID.randomUUID().toString(),
                body(name, null, null, ownerEmail("billingowner"),
                        "M105 Billing Branch " + RUN, PASSWORD));
        assertEquals(403, result.status(), result.raw());
        assertEquals(0, organisationsByName(name));
        assertEquals(0, usersByEmail(ownerEmail("billingowner")));
    }
}
