package com.truereport.identity;

import com.truereport.shared.security.CurrentUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M2-02 audit unification: a mutation via a migrated legacy caller
 * (StaffService, formerly AuditService) writes exactly one
 * platform_audit_events row carrying organisation/workshop ids, the
 * legacy audit_events table receives nothing, and a failed login still
 * commits its audit row despite the caller's transaction rolling back
 * (former AuditService.recordAuth REQUIRES_NEW semantics, now in
 * FieldAuditService.recordAuth).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class AuditUnificationTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private StaffService staff;
    @Autowired
    private com.truereport.tenancy.OrganisationRepository organisations;
    @Autowired
    private com.truereport.tenancy.WorkshopRepository workshops;
    @Autowired
    private UserRepository users;
    @Autowired
    private com.truereport.tenancy.WorkshopMembershipRepository memberships;
    @Autowired
    private PasswordEncoder passwordEncoder;

    @LocalServerPort
    private int port;

    private UUID organisationId;
    private UUID workshopId;
    private UUID technicianId;
    private UUID loginUserId;

    private int platformCount(String action, UUID entityId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code = ? AND entity_id = ?",
                Integer.class, action, entityId.toString());
        return count == null ? 0 : count;
    }

    private int legacyCount(String action, UUID entityId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM audit_events WHERE action = ? AND entity_id = UNHEX(REPLACE(?, '-', ''))",
                Integer.class, action, entityId.toString());
        return count == null ? 0 : count;
    }

    @Test
    void migratedStaffMutationWritesExactlyOnePlatformRowWithOrgAndWorkshop() {
        organisationId = organisations.saveAndFlush(new com.truereport.tenancy.Organisation(
                "Audit unification test",
                "audit-test-" + UUID.randomUUID().toString().substring(0, 8))).getId();
        var workshop = new com.truereport.tenancy.Workshop("Audit unification branch");
        workshop.setOrganisationId(organisationId);
        workshop = workshops.saveAndFlush(workshop);
        workshopId = workshop.getId();
        var technician = users.saveAndFlush(
                new User(UUID.randomUUID() + "@audit.test", "test-hash", "Audit Tech"));
        technicianId = technician.getId();
        memberships.saveAndFlush(new com.truereport.tenancy.WorkshopMembership(
                workshopId, technicianId, com.truereport.tenancy.WorkshopRole.TECHNICIAN, true));

        var caller = new CurrentUser(UUID.randomUUID(), "admin@audit.test", "WORKSHOP_ADMIN",
                workshopId, null, organisationId, "WORKSHOP", null, Set.of(workshopId));

        int legacyBefore = legacyCount("TECHNICIAN_DEACTIVATED", technicianId);
        assertEquals(0, platformCount("TECHNICIAN_DEACTIVATED", technicianId));

        staff.setTechnicianEnabled(caller, technicianId, false, "Off duty");

        assertEquals(1, platformCount("TECHNICIAN_DEACTIVATED", technicianId),
                "exactly one platform_audit_events row");
        assertEquals(legacyBefore, legacyCount("TECHNICIAN_DEACTIVATED", technicianId),
                "legacy audit_events receives nothing");
        Map<String, Object> row = jdbc.queryForMap(
                "SELECT organisation_id, workshop_id, actor_role, after_json "
                        + "FROM platform_audit_events WHERE action_code = 'TECHNICIAN_DEACTIVATED' "
                        + "AND entity_id = ?",
                technicianId.toString());
        assertEquals(organisationId.toString(), row.get("organisation_id"));
        assertEquals(workshopId.toString(), row.get("workshop_id"));
        assertEquals("WORKSHOP_ADMIN", row.get("actor_role"));
        assertTrue(String.valueOf(row.get("after_json")).contains("previousStatus"),
                row.toString());
    }

    @Test
    void failedLoginAuditSurvivesRollbackInPlatformTableOnly() {
        var user = users.saveAndFlush(new User(
                "audit-login-" + UUID.randomUUID() + "@audit.test",
                passwordEncoder.encode("Correct-Horse-1!"), "Audit Login"));
        loginUserId = user.getId();
        String email = user.getEmail();

        var client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        assertThrows(HttpClientErrorException.Unauthorized.class, () -> client.post()
                .uri("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", email, "password", "wrong-password"))
                .retrieve().toEntity(String.class));

        assertEquals(1, platformCount("LOGIN_FAILED", loginUserId),
                "REQUIRES_NEW auth audit commits despite login rollback");
        assertEquals(0, legacyCount("LOGIN_FAILED", loginUserId),
                "legacy audit_events receives nothing");
    }

    @AfterEach
    void cleanup() {
        try {
            if (technicianId != null) {
                jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?",
                        technicianId.toString());
                jdbc.update("DELETE FROM audit_events WHERE entity_id = UNHEX(REPLACE(?, '-', ''))",
                        technicianId.toString());
                jdbc.update("DELETE FROM workshop_memberships WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                        technicianId.toString());
            }
            if (loginUserId != null) {
                jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ?",
                        loginUserId.toString());
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                        loginUserId.toString());
            }
            if (technicianId != null) {
                users.deleteById(technicianId);
            }
            if (loginUserId != null) {
                users.deleteById(loginUserId);
            }
            if (workshopId != null) {
                workshops.deleteById(workshopId);
            }
            if (organisationId != null) {
                organisations.deleteById(organisationId);
            }
        } catch (RuntimeException ignored) {
        }
    }
}
