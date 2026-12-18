package com.truereport.dataprivacy;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.shared.security.PiiCipher;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.support.TestCredentials;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembership;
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
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import javax.sql.DataSource;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-09 org data rights against the real schema (V187): export isolation
 * between two organisations, no credentials in the bundle, single-use
 * short-lived download links, ORG_OWNER-only access, delete request ->
 * platform-OWNER slug confirmation -> soft delete + anonymisation + login
 * blocked, legal hold refusal, and audit rows for both actions.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        // The test drives the worker directly so the background tick never races it.
        "truereport.data-rights.worker-enabled=false",
})
class OrgDataRightsIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private DataSource dataSource;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PasswordEncoder encoder;
    @Autowired
    private UserRepository users;
    @Autowired
    private OrganisationRepository organisations;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private OrganisationMembershipRepository orgMemberships;
    @Autowired
    private OrganisationMembershipBranchRepository orgBranches;
    @Autowired
    private WorkshopMembershipRepository workshopMemberships;
    @Autowired
    private OrgDataExportService exports;
    @Autowired
    private PiiCipher pii;
    @Autowired
    private ObjectStorage storage;

    @LocalServerPort
    private int port;

    private final List<UUID> orgIds = new ArrayList<>();
    private final List<UUID> workshopIds = new ArrayList<>();
    private final List<UUID> userIds = new ArrayList<>();

    private UUID orgA;
    private UUID orgB;
    private UUID branchA;
    private UUID ownerAId;
    private String slugA;
    private String ownerAEmail;
    private String adminAEmail;
    private String ownerBEmail;
    private String platformOwnerEmail;
    private String jobAId;
    private String jobBId;
    private String linkAId;

    @BeforeEach
    void fixtures() {
        Fixture a = organisation("a");
        orgA = a.org().getId();
        slugA = a.org().getSlug();
        branchA = a.branch().getId();
        UserFixture ownerA = user("owner.a", a.org(), "ORG_OWNER", a.branch());
        ownerAId = ownerA.id();
        ownerAEmail = ownerA.email();
        adminAEmail = user("admin.a", a.org(), "ORG_ADMIN", a.branch()).email();
        Fixture b = organisation("b");
        orgB = b.org().getId();
        ownerBEmail = user("owner.b", b.org(), "ORG_OWNER", b.branch()).email();
        platformOwnerEmail = platformOwner();
        jobAId = job(a.org().getId(), a.branch(), "M609-A-" + RUN, "Customer A");
        jobBId = job(b.org().getId(), b.branch(), "M609-B-" + RUN, "Customer B");
        linkAId = publicLink(a.branch());
    }

    // ---------------------------------------------------------------- export

    @Test
    void exportBundleIsScopedToOneOrganisationAndCarriesNoCredentials() throws IOException {
        String token = login(ownerAEmail);
        JsonNode created = requestExport(token, orgA, 202);
        String exportId = created.get("id").asText();
        assertEquals("QUEUED", created.get("status").asText());

        assertTrue(exports.processNextQueued(), "worker processed the queued export");

        JsonNode status = call("GET", "/api/v1/org/data-exports/" + exportId, token, null).body();
        assertEquals("READY", status.get("status").asText(), status.toString());
        assertNotNull(status.get("downloadPath"), "READY exports expose a short-lived path");

        Map<String, byte[]> entries = unzip(download(status.get("downloadPath").asText(), token));
        assertTrue(entries.containsKey("README.txt"));
        assertTrue(entries.containsKey("organisation.json"));
        assertTrue(entries.containsKey("users.csv"));
        assertTrue(entries.containsKey("jobs.csv"));
        assertTrue(entries.containsKey("report-snapshots.jsonl"));
        assertTrue(entries.containsKey("evidence-manifest.csv"));
        assertTrue(entries.containsKey("invoices.csv"));

        String organisationJson = text(entries, "organisation.json");
        assertTrue(organisationJson.contains(slugA), "own org exported");
        assertFalse(organisationJson.contains(orgB.toString()), "other org never exported");
        String usersCsv = text(entries, "users.csv");
        assertTrue(usersCsv.contains(ownerAEmail));
        assertTrue(usersCsv.contains(adminAEmail));
        assertFalse(usersCsv.contains(ownerBEmail), "other org's users never exported");
        assertFalse(usersCsv.toLowerCase().contains("password"),
                "no credential columns in the export");

        String jobsCsv = text(entries, "jobs.csv");
        assertTrue(jobsCsv.contains("Customer A"), "customer PII is decrypted for the owner");
        assertFalse(jobsCsv.contains("Customer B"), "other org's jobs never exported");

        assertEquals(404, call("GET", "/api/v1/org/data-exports/" + exportId,
                login(ownerBEmail), null).status(), "status is org-scoped");

        assertTrue(jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_audit_events
                WHERE action_code = 'ORG_DATA_EXPORT_REQUESTED' AND organisation_id = ?
                """, Integer.class, orgA.toString()) >= 1, "export request audited");
        assertTrue(jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_audit_events
                WHERE action_code = 'ORG_DATA_EXPORT_DOWNLOADED' AND organisation_id = ?
                """, Integer.class, orgA.toString()) >= 1, "download audited");
    }

    @Test
    void downloadLinkIsSingleUse() throws IOException {
        String token = login(ownerAEmail);
        String exportId = requestExport(token, orgA, 202).get("id").asText();
        exports.processNextQueued();
        String path = call("GET", "/api/v1/org/data-exports/" + exportId, token, null)
                .body().get("downloadPath").asText();

        assertEquals(200, download(path, token).length > 0 ? 200 : 0);
        assertEquals(404, downloadStatus(path, token), "the token is consumed once");
    }

    @Test
    void onlyOrgOwnerMayRequestExportOrDeletion() {
        String admin = login(adminAEmail);
        assertEquals(403, call("POST", "/api/v1/org/data-export", admin, Map.of()).status());
        assertEquals(403, call("POST", "/api/v1/org/data-delete-request", admin, Map.of()).status());
        assertEquals(403, call("GET", "/api/v1/org/data-exports", admin, null).status());
    }

    // ---------------------------------------------------------------- delete

    @Test
    void platformOwnerConfirmsBySlugAndTheOrgIsSoftDeletedAnonymisedAndLoginBlocked() {
        String ownerToken = login(ownerAEmail);
        JsonNode requested = call("POST", "/api/v1/org/data-delete-request", ownerToken,
                Map.of("reason", "customer request")).body();
        assertEquals("PENDING_REVIEW", requested.get("status").asText());
        String requestId = requested.get("id").asText();

        String platform = login(platformOwnerEmail);
        String path = "/api/v1/platform/organisations/" + orgA
                + "/data-delete-requests/" + requestId + "/confirm";
        assertEquals(422, call("POST", path, platform, Map.of("confirmSlug", "wrong")).status(),
                "typed slug is the confirm token");
        assertEquals(403, call("POST", path, ownerToken, Map.of("confirmSlug", slugA)).status(),
                "only a platform owner confirms");

        JsonNode confirmed = call("POST", path, platform, Map.of("confirmSlug", slugA)).body();
        assertEquals("CONFIRMED", confirmed.get("status").asText(), confirmed.toString());

        Map<String, Object> org = jdbc.queryForMap("""
                SELECT name, status, contact_email, deleted_at, anonymised_at
                FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))
                """, orgA.toString());
        assertEquals("DISABLED", org.get("status"));
        assertEquals("Deleted organisation", org.get("name"));
        assertNull(org.get("contact_email"));
        assertNotNull(org.get("deleted_at"));
        assertNotNull(org.get("anonymised_at"));

        Map<String, Object> owner = jdbc.queryForMap("""
                SELECT email, status FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))
                """, ownerAId.toString());
        assertEquals("DISABLED", owner.get("status"));
        assertTrue(String.valueOf(owner.get("email")).startsWith("deleted-"),
                "sole-org member anonymised");

        assertEquals("REVOKED", jdbc.queryForObject("""
                SELECT status FROM public_share_links WHERE id = UNHEX(REPLACE(?, '-', ''))
                """, String.class, linkAId), "public links 404 after deletion");

        assertEquals(401, call("POST", "/api/v1/auth/login", null,
                Map.of("email", ownerAEmail, "password", PASSWORD)).status(),
                "deleted org's owner can no longer log in");

        Map<String, Object> otherOrg = jdbc.queryForMap("""
                SELECT status FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))
                """, orgB.toString());
        assertEquals("ACTIVE", otherOrg.get("status"), "other organisation untouched");
        assertEquals(200, call("POST", "/api/v1/auth/login", null,
                Map.of("email", ownerBEmail, "password", PASSWORD)).status());

        assertEquals(2, jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_audit_events
                WHERE action_code IN ('ORG_DATA_DELETE_REQUESTED', 'ORG_DATA_DELETE_CONFIRMED')
                  AND organisation_id = ?
                """, Integer.class, orgA.toString()), "request and confirmation audited");
    }

    @Test
    void legalHoldBlocksDeletionRequests() {
        jdbc.update("UPDATE organisations SET retention_hold = TRUE WHERE id = UNHEX(REPLACE(?, '-', ''))",
                orgA.toString());
        assertEquals(409, call("POST", "/api/v1/org/data-delete-request",
                login(ownerAEmail), Map.of()).status());
    }

    // ---------------------------------------------------------------- helpers

    private record Fixture(Organisation org, Workshop branch) {
    }

    private record UserFixture(String email, UUID id) {
    }

    private Fixture organisation(String label) {
        Organisation org = organisations.save(
                new Organisation("M609 Org " + label + " " + RUN, "m609-" + label + "-" + RUN));
        orgIds.add(org.getId());
        Workshop branch = new Workshop("M609 Branch " + label + " " + RUN);
        branch.setOrganisationId(org.getId());
        Workshop saved = workshops.save(branch);
        workshopIds.add(saved.getId());
        return new Fixture(org, saved);
    }

    private UserFixture user(String label, Organisation org, String orgRole, Workshop branch) {
        String email = "m609." + label + "." + RUN + "@truereport.test";
        User user = new User(email, encoder.encode(PASSWORD), "M609 " + label);
        user.setStatus(UserStatus.ACTIVE);
        UUID id = users.save(user).getId();
        userIds.add(id);
        OrganisationMembership membership =
                orgMemberships.save(new OrganisationMembership(org.getId(), id, orgRole, true));
        orgBranches.save(new com.truereport.tenancy.OrganisationMembershipBranch(
                membership.getId(), branch.getId()));
        workshopMemberships.save(new WorkshopMembership(branch.getId(), id,
                WorkshopRole.WORKSHOP_ADMIN, true));
        return new UserFixture(email, id);
    }

    private String platformOwner() {
        String email = "m609.platform.owner." + RUN + "@truereport.test";
        User user = new User(email, encoder.encode(PASSWORD), "M609 Platform Owner");
        user.setStatus(UserStatus.ACTIVE);
        user.setPlatformRole("OWNER");
        userIds.add(users.save(user).getId());
        return email;
    }

    private String job(UUID organisationId, Workshop branch, String reference, String customerName) {
        String id = UUID.randomUUID().toString();
        executeForeignKeysOff("""
                INSERT INTO platform_jobs
                    (id, workshop_id, organisation_id, reference, status, review_status,
                     publication_status, template_version_id, customer_name, customer_phone,
                     customer_email, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                     vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                     consent_granted, created_by, created_at, updated_at)
                VALUES (?, ?, ?, ?, 'PUBLISHED', 'APPROVED', 'PUBLISHED', ?, ?, ?, ?, ?, 'Toyota',
                        'Yaris', 2020, ?, 1000, 'KM', 'AUTOMATIC', 'PETROL', TRUE, ?, ?, ?)
                """, id, branch.getId().toString(), organisationId.toString(), reference,
                UUID.randomUUID().toString(),
                pii.encrypt(customerName), pii.encrypt("+971500000000"),
                pii.encrypt("customer@example.test"), pii.encrypt("VIN" + RUN),
                pii.encrypt("PLATE" + RUN), UUID.randomUUID().toString(),
                new java.sql.Timestamp(System.currentTimeMillis()),
                new java.sql.Timestamp(System.currentTimeMillis()));
        return id;
    }

    private String publicLink(Workshop branch) {
        String id = UUID.randomUUID().toString();
        executeForeignKeysOff("""
                INSERT INTO public_share_links
                    (id, workshop_id, report_version_id, status, pdf_download_enabled,
                     activated_at, created_at, updated_at, version)
                VALUES (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')),
                        UNHEX(REPLACE(?, '-', '')), 'ACTIVE', FALSE, UTC_TIMESTAMP(6),
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """, id, branch.getId().toString(), UUID.randomUUID().toString());
        return id;
    }

    private void executeForeignKeysOff(String sql, Object... params) {
        try (Connection connection = dataSource.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            try (var toggle = connection.createStatement()) {
                toggle.execute("SET FOREIGN_KEY_CHECKS=0");
            }
            try {
                for (int i = 0; i < params.length; i++) {
                    statement.setObject(i + 1, params[i]);
                }
                statement.executeUpdate();
            } finally {
                try (var toggle = connection.createStatement()) {
                    toggle.execute("SET FOREIGN_KEY_CHECKS=1");
                }
            }
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    // ------------------------------------------------------------- http/utils

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private HttpResult call(String method, String path, String token, Object body) {
        try {
            ResponseEntity<String> response;
            if ("GET".equals(method)) {
                var request = client().get().uri(path);
                if (token != null) {
                    request.header("Authorization", "Bearer " + token);
                }
                response = request.retrieve().toEntity(String.class);
            } else {
                var request = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
                if (token != null) {
                    request.header("Authorization", "Bearer " + token);
                }
                response = request.body(body == null ? Map.of() : body)
                        .retrieve().toEntity(String.class);
            }
            return new HttpResult(response.getStatusCode().value(), parse(response.getBody()),
                    response.getBody());
        } catch (HttpStatusCodeException exception) {
            return new HttpResult(exception.getStatusCode().value(),
                    parse(exception.getResponseBodyAsString()),
                    exception.getResponseBodyAsString());
        }
    }

    private byte[] download(String path, String token) {
        return client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().body(byte[].class);
    }

    private int downloadStatus(String path, String token) {
        try {
            client().get().uri(path).header("Authorization", "Bearer " + token)
                    .retrieve().body(byte[].class);
            return 200;
        } catch (HttpStatusCodeException exception) {
            return exception.getStatusCode().value();
        }
    }

    private String login(String email) {
        HttpResult result = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", PASSWORD));
        assertEquals(200, result.status(), result.raw());
        return result.body().get("accessToken").asText();
    }

    private JsonNode requestExport(String token, UUID organisationId, int expectedStatus) {
        HttpResult result = call("POST", "/api/v1/org/data-export", token, Map.of());
        assertEquals(expectedStatus, result.status(), result.raw());
        return result.body();
    }

    private JsonNode parse(String body) {
        if (body == null || body.isBlank()) {
            return objectMapper.createObjectNode();
        }
        try {
            return objectMapper.readTree(body);
        } catch (Exception exception) {
            return objectMapper.createObjectNode();
        }
    }

    private static Map<String, byte[]> unzip(byte[] content) throws IOException {
        Map<String, byte[]> entries = new LinkedHashMap<>();
        try (ZipInputStream zip = new ZipInputStream(new ByteArrayInputStream(content))) {
            ZipEntry entry;
            while ((entry = zip.getNextEntry()) != null) {
                entries.put(entry.getName(), zip.readAllBytes());
            }
        }
        return entries;
    }

    private static String text(Map<String, byte[]> entries, String name) {
        return new String(entries.get(name), StandardCharsets.UTF_8);
    }

    @AfterEach
    void cleanup() {
        for (UUID orgId : orgIds) {
            String hex = orgId.toString().replace("-", "");
            List<String> storageKeys = jdbc.queryForList(
                    "SELECT storage_key FROM org_data_export_jobs WHERE organisation_id = UNHEX(?)",
                    String.class, hex);
            for (String key : storageKeys) {
                if (key != null) {
                    try {
                        storage.delete(key);
                    } catch (RuntimeException ignored) {
                    }
                }
            }
            executeForeignKeysOff("DELETE FROM org_data_export_links WHERE export_id IN"
                    + " (SELECT id FROM org_data_export_jobs WHERE organisation_id = UNHEX(?))", hex);
            executeForeignKeysOff("DELETE FROM org_data_export_jobs WHERE organisation_id = UNHEX(?)", hex);
            executeForeignKeysOff("DELETE FROM org_data_delete_requests WHERE organisation_id = UNHEX(?)", hex);
            executeForeignKeysOff("DELETE FROM platform_jobs WHERE workshop_id IN"
                    + " (SELECT CAST(CONCAT(SUBSTR(HEX(id),1,8),'-',SUBSTR(HEX(id),9,4),'-',"
                    + "SUBSTR(HEX(id),13,4),'-',SUBSTR(HEX(id),17,4),'-',SUBSTR(HEX(id),21)) AS CHAR)"
                    + " FROM workshops WHERE organisation_id = UNHEX(?))", hex);
        }
        for (UUID userId : userIds) {
            String hex = userId.toString().replace("-", "");
            executeForeignKeysOff("DELETE FROM refresh_tokens WHERE user_id = UNHEX(?)", hex);
            executeForeignKeysOff("DELETE FROM account_idempotency_keys WHERE actor_user_id = UNHEX(?)", hex);
        }
        for (UUID orgId : orgIds) {
            String hex = orgId.toString().replace("-", "");
            executeForeignKeysOff("DELETE FROM organisation_membership_branches WHERE organisation_membership_id"
                    + " IN (SELECT id FROM organisation_memberships WHERE organisation_id = UNHEX(?))", hex);
            executeForeignKeysOff("DELETE FROM organisation_memberships WHERE organisation_id = UNHEX(?)", hex);
        }
        for (UUID workshopId : workshopIds) {
            String hex = workshopId.toString().replace("-", "");
            executeForeignKeysOff("DELETE FROM workshop_memberships WHERE workshop_id = UNHEX(?)", hex);
            executeForeignKeysOff("DELETE FROM public_share_links WHERE workshop_id = UNHEX(?)", hex);
        }
        for (UUID workshopId : workshopIds) {
            executeForeignKeysOff("DELETE FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    workshopId.toString());
        }
        for (UUID userId : userIds) {
            executeForeignKeysOff("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    userId.toString());
        }
        for (UUID orgId : orgIds) {
            executeForeignKeysOff("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))",
                    orgId.toString());
        }
    }
}
