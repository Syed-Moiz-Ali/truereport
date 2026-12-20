package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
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
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M2-06 management transfer cockpit: org-scoped authorisation over
 * {@link HierarchyService#transferUser}, the outstanding-work summary,
 * required reason, audit payload (reason + before/after org/branch) and
 * session revocation. Cross-organisation stays Platform Admin-only (Q138
 * default).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ManagementTransferIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = TestCredentials.devSeedPassword();
    private static final String PLATFORM_EMAIL = "platform@truereport.test";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private PasswordEncoder encoder;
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

    @LocalServerPort
    private int port;

    private final List<UUID> userIds = new ArrayList<>();
    private final List<String> jobIds = new ArrayList<>();
    private UUID orgA;
    private UUID orgB;
    private UUID branchA1;
    private UUID branchA2;
    private UUID branchB;

    private record HttpResult(int status, JsonNode body, String raw) {
    }

    @BeforeEach
    void setUp() {
        orgA = organisations.save(new Organisation("M206 Org A " + RUN, "m206-a-" + RUN)).getId();
        orgB = organisations.save(new Organisation("M206 Org B " + RUN, "m206-b-" + RUN)).getId();
        branchA1 = branch(orgA, "M206 Branch A1 " + RUN);
        branchA2 = branch(orgA, "M206 Branch A2 " + RUN);
        branchB = branch(orgB, "M206 Branch B " + RUN);
    }

    private UUID branch(UUID orgId, String name) {
        Workshop workshop = new Workshop(name);
        workshop.setOrganisationId(orgId);
        return workshops.save(workshop).getId();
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

    private User fixtureUser(String label) {
        User user = new User("m206." + label + "." + RUN + "@truereport.test",
                encoder.encode(PASSWORD), "M2-06 " + label);
        user.setStatus(UserStatus.ACTIVE);
        userIds.add(users.save(user).getId());
        return user;
    }

    @Autowired
    private UserRepository users;

    private User technicianIn(UUID workshopId, String label) {
        User user = fixtureUser(label);
        workshopMemberships.save(new WorkshopMembership(workshopId, user.getId(),
                WorkshopRole.TECHNICIAN, true));
        return user;
    }

    private String tokenOf(String email) {
        HttpResult result = call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", PASSWORD));
        assertEquals(200, result.status(), result.raw());
        return result.body().get("accessToken").asText();
    }

    private String transferPath(UUID userId) {
        return "/api/v1/org/staff/" + userId + "/transfer";
    }

    private HttpResult transfer(String token, UUID userId, UUID target, String reason) {
        return call("POST", transferPath(userId), token,
                Map.of("workshopId", target.toString(), "reason", reason));
    }

    private void insertJob(UUID workshopId, UUID technicianId, String status, String templateVersionId) {
        String jobId = UUID.randomUUID().toString();
        jobIds.add(jobId);
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, created_by,
                 created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, ?, 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, 'QA', 'QA',
                        'QA', 'QA', 'QA', 2020, 'QA', 1, 'KM', 'AUTOMATIC', 'PETROL', ?,
                        UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), ?)
                """, jobId, workshopId.toString(), "M206-" + jobId.substring(0, 8), status,
                templateVersionId, technicianId.toString(), technicianId.toString(),
                orgA.toString());
    }

    @Test
    void summaryCountsOutstandingWorkAndOwnerTransferAuditsReasonAndScope() {
        User owner = fixtureUser("owner");
        orgMemberships.save(new OrganisationMembership(orgA, owner.getId(), "ORG_OWNER", true));
        User tech = technicianIn(branchA1, "tech-summary");
        String ownerToken = tokenOf(owner.getEmail());

        String template = jdbc.query("""
                SELECT id FROM platform_template_versions LIMIT 1
                """, rs -> rs.next() ? rs.getString(1) : null);
        org.junit.jupiter.api.Assumptions.assumeTrue(template != null,
                "no template version seeded in this database");
        insertJob(branchA1, tech.getId(), "IN_PROGRESS", template);
        insertJob(branchA1, tech.getId(), "PENDING_REVIEW", template);
        insertJob(branchA1, tech.getId(), "APPROVED", template);

        // A live session of the technician, to prove the transfer revokes it.
        assertEquals(200, call("POST", "/api/v1/auth/login", null,
                Map.of("email", tech.getEmail(), "password", PASSWORD)).status());

        HttpResult summary = call("GET",
                "/api/v1/org/staff/" + tech.getId() + "/transfer-summary", ownerToken, null);
        assertEquals(200, summary.status(), summary.raw());
        assertEquals(2, summary.body().get("openJobs").asLong(), summary.raw());
        assertEquals(1, summary.body().get("inProgressJobs").asLong(), summary.raw());
        assertEquals(1, summary.body().get("pendingReviewJobs").asLong(), summary.raw());
        assertEquals(branchA1.toString(), summary.body().get("currentWorkshopId").asText());
        assertEquals(true, summary.body().get("offlineWorkMayExist").asBoolean());
        assertNotNull(summary.body().get("lastActivityAt").asText());

        HttpResult moved = transfer(ownerToken, tech.getId(), branchA2, "QA transfer reason");
        assertEquals(200, moved.status(), moved.raw());
        assertEquals(branchA2.toString(), moved.body().get("workshopId").asText());

        Map<String, Object> auditRow = jdbc.queryForMap("""
                SELECT reason, after_json FROM platform_audit_events
                WHERE action_code = 'ACCOUNT_TRANSFERRED' AND entity_id = ?
                ORDER BY occurred_at DESC LIMIT 1
                """, tech.getId().toString());
        assertEquals("QA transfer reason", auditRow.get("reason"));
        String after = String.valueOf(auditRow.get("after_json"));
        assertTrue(after.contains(branchA1.toString()), after);
        assertTrue(after.contains(branchA2.toString()), after);
        assertTrue(after.contains(orgA.toString()), after);
        assertTrue(after.contains("outstandingJobs"), after);

        Integer liveTokens = jdbc.queryForObject("""
                SELECT COUNT(*) FROM refresh_tokens
                WHERE user_id = UNHEX(REPLACE(?, '-', '')) AND revoked_at IS NULL
                """, Integer.class, tech.getId().toString());
        assertEquals(0, liveTokens == null ? -1 : liveTokens.intValue());
    }

    @Test
    void orgAdminMayTransferAndBranchAdminIsScopedToItsSourceBranch() {
        User admin = fixtureUser("admin");
        orgMemberships.save(new OrganisationMembership(orgA, admin.getId(), "ORG_ADMIN", true));
        String adminToken = tokenOf(admin.getEmail());
        User techByAdmin = technicianIn(branchA1, "tech-admin");
        assertEquals(200, transfer(adminToken, techByAdmin.getId(), branchA2,
                "org admin move").status());

        User branchAdmin = fixtureUser("branch-admin");
        workshopMemberships.save(new WorkshopMembership(branchA1, branchAdmin.getId(),
                WorkshopRole.WORKSHOP_ADMIN, true));
        String branchToken = tokenOf(branchAdmin.getEmail());

        User techInA1 = technicianIn(branchA1, "tech-branch-a1");
        assertEquals(200, transfer(branchToken, techInA1.getId(), branchA2,
                "branch admin move").status());

        User techInA2 = technicianIn(branchA2, "tech-branch-a2");
        assertEquals(404, transfer(branchToken, techInA2.getId(), branchA1,
                "out of scope").status());
        assertEquals(404, call("GET", "/api/v1/org/staff/" + techInA2.getId()
                + "/transfer-summary", branchToken, null).status());
    }

    @Test
    void areaManagerNeedsBothBranchesAssigned() {
        User area = fixtureUser("area");
        OrganisationMembership areaMembership = orgMemberships.save(
                new OrganisationMembership(orgA, area.getId(), "AREA_MANAGER", true));
        orgBranches.save(new OrganisationMembershipBranch(areaMembership.getId(), branchA1));
        String areaToken = tokenOf(area.getEmail());
        User tech = technicianIn(branchA1, "tech-area");
        User techA2 = technicianIn(branchA2, "tech-area-unassigned");

        // Target branch not assigned -> neutral 404; unassigned source -> 404.
        assertEquals(404, transfer(areaToken, tech.getId(), branchA2, "area move").status());
        assertEquals(404, call("GET", "/api/v1/org/staff/" + techA2.getId()
                + "/transfer-summary", areaToken, null).status());

        orgBranches.save(new OrganisationMembershipBranch(areaMembership.getId(), branchA2));
        assertEquals(200, transfer(areaToken, tech.getId(), branchA2, "area move").status());
    }

    @Test
    void crossOrganisationIsPlatformOnlyAndReasonIsRequired() {
        User owner = fixtureUser("owner-cross");
        orgMemberships.save(new OrganisationMembership(orgA, owner.getId(), "ORG_OWNER", true));
        String ownerToken = tokenOf(owner.getEmail());
        User tech = technicianIn(branchA1, "tech-cross");

        assertEquals(403, transfer(ownerToken, tech.getId(), branchB, "cross org").status());

        String platformToken = tokenOf(PLATFORM_EMAIL);
        HttpResult moved = transfer(platformToken, tech.getId(), branchB, "platform cross org");
        assertEquals(200, moved.status(), moved.raw());
        assertEquals(branchB.toString(), moved.body().get("workshopId").asText());

        User tech2 = technicianIn(branchA1, "tech-reason");
        HttpResult blank = transfer(ownerToken, tech2.getId(), branchA2, "   ");
        assertEquals(422, blank.status(), blank.raw());
        assertTrue(blank.raw().contains("reason"), blank.raw());
    }

    @Test
    void branchDirectoryIsScopedByRole() {
        User owner = fixtureUser("owner-dir");
        orgMemberships.save(new OrganisationMembership(orgA, owner.getId(), "ORG_OWNER", true));
        String ownerToken = tokenOf(owner.getEmail());
        HttpResult all = call("GET", "/api/v1/org/branches", ownerToken, null);
        assertEquals(200, all.status(), all.raw());
        assertEquals(2, all.body().size(), all.raw());

        User area = fixtureUser("area-dir");
        OrganisationMembership areaMembership = orgMemberships.save(
                new OrganisationMembership(orgA, area.getId(), "AREA_MANAGER", true));
        orgBranches.save(new OrganisationMembershipBranch(areaMembership.getId(), branchA1));
        HttpResult assigned = call("GET", "/api/v1/org/branches", tokenOf(area.getEmail()), null);
        assertEquals(200, assigned.status(), assigned.raw());
        assertEquals(1, assigned.body().size(), assigned.raw());
        assertEquals(branchA1.toString(), assigned.body().get(0).get("id").asText());

        User techUser = technicianIn(branchA1, "tech-dir");
        assertEquals(403, call("GET", "/api/v1/org/branches", tokenOf(techUser.getEmail()),
                null).status());

        // A workshop admin may list branches of its organisation but not another org's.
        User branchAdmin = fixtureUser("branch-dir");
        workshopMemberships.save(new WorkshopMembership(branchA1, branchAdmin.getId(),
                WorkshopRole.WORKSHOP_ADMIN, true));
        HttpResult branchView = call("GET", "/api/v1/org/branches",
                tokenOf(branchAdmin.getEmail()), null);
        assertEquals(200, branchView.status(), branchView.raw());
        assertEquals(2, branchView.body().size(), branchView.raw());
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
                for (UUID org : List.of(orgA, orgB)) {
                    String orgId = org.toString();
                    jdbc.update("DELETE FROM organisation_membership_branches WHERE organisation_membership_id IN"
                            + " (SELECT id FROM organisation_memberships WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM organisation_memberships WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM platform_audit_events WHERE organisation_id = ?", orgId);
                    jdbc.update("DELETE FROM workshop_memberships WHERE workshop_id IN"
                            + " (SELECT id FROM workshops WHERE organisation_id = UUID_TO_BIN(?, 0))", orgId);
                    jdbc.update("DELETE FROM workshops WHERE organisation_id = UUID_TO_BIN(?, 0)", orgId);
                    jdbc.update("DELETE FROM organisations WHERE id = UUID_TO_BIN(?, 0)", orgId);
                }
                for (UUID userId : userIds) {
                    jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                            userId.toString());
                    jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ?"
                            + " OR entity_id = ?", userId.toString(), userId.toString());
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
