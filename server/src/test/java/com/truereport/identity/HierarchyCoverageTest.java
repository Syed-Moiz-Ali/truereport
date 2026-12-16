package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (tenant authorization / hierarchy): guards and branches of
 * HierarchyService + StaffController that happy-path tests do not reach —
 * filter validation, search, role chains, idempotency replay/reuse,
 * duplicate-email conflicts, last-admin guards, transfer conflicts,
 * password-reset scoping, staff surface role enforcement, audit listing
 * and export. DB assertions on memberships/users/audit rows.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class HierarchyCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PW = "QaHierarchy#2026!";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private WorkshopMembershipRepository memberships;

    @LocalServerPort
    private int port;

    private final List<String> createdUserIds = new ArrayList<>();
    private String workshopAId;
    private String workshopBId;
    private String adminBId;

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode read(String body) {
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body,
                                       String idem) {
        RestClient.RequestHeadersSpec<?> req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PATCH" -> client().patch().uri(path).contentType(MediaType.APPLICATION_JSON);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        if (idem != null) {
            req.header("Idempotency-Key", idem);
        }
        var out = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return out.retrieve().toEntity(String.class);
    }

    private JsonNode json(String method, String path, String token, Object body, String idem) {
        return read(raw(method, path, token, body, idem).getBody());
    }

    private JsonNode login(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()), null);
    }

    private String tokenOf(String email) {
        return login(email).get("accessToken").asText();
    }

    private static String bytesToUuid(byte[] bytes) {
        java.nio.ByteBuffer bb = java.nio.ByteBuffer.wrap(bytes);
        return new java.util.UUID(bb.getLong(), bb.getLong()).toString();
    }

    private String email(String tag) {
        return "qa.hier" + tag + "." + RUN + "@truereport.test";
    }

    private void expectStatus(String code, int status, Runnable action) {
        try {
            action.run();
            fail("expected " + status + " " + code);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(code), e.getResponseBodyAsString());
        }
    }

    private void setupWorkshops() {
        if (workshopAId != null) {
            return;
        }
        for (var row : jdbc.queryForList("SELECT id, name FROM workshops")) {
            Object rawId = row.get("id");
            String id = rawId instanceof byte[] bytes
                    ? bytesToUuid(bytes)
                    : String.valueOf(rawId);
            if ("Workshop A".equals(row.get("name"))) {
                workshopAId = id;
            }
            if ("Workshop B".equals(row.get("name"))) {
                workshopBId = id;
            }
        }
        var adminB = jdbc.queryForList(
                "SELECT id FROM users WHERE email_normalized = 'admin.b@truereport.test'");
        Object rawAdmin = adminB.get(0).get("id");
        adminBId = rawAdmin instanceof byte[] bytes
                ? bytesToUuid(bytes)
                : String.valueOf(rawAdmin);
    }

    private JsonNode createWorkshopAdminB(String platTok, String tag) {
        JsonNode created = json("POST", "/api/v1/platform/users", platTok, Map.of(
                "email", email(tag),
                "displayName", "Hier Admin " + tag,
                "temporaryPassword", PW,
                "role", "WORKSHOP_ADMIN",
                "workshopId", workshopBId), "hier-wa-" + tag + "-" + RUN);
        createdUserIds.add(created.get("userId").asText());
        return created;
    }

    private JsonNode createTechnician(String wsTok, String tag) {
        JsonNode created = json("POST", "/api/v1/workshop/technicians", wsTok, Map.of(
                "email", email(tag),
                "displayName", "Hier Tech " + tag,
                "initialPassword", PW), "hier-tech-" + tag + "-" + RUN);
        createdUserIds.add(created.get("userId").asText());
        return created;
    }

    @Test
    void hierarchyFiltersSearchAndDetail() {
        setupWorkshops();
        String plat = tokenOf("platform@truereport.test");

        expectStatus("INVALID_FILTER", 400,
                () -> raw("GET", "/api/v1/platform/hierarchy?status=BOGUS", plat, null, null));
        expectStatus("NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/platform/workshops/" + UUID.randomUUID() + "/hierarchy",
                        plat, null, null));

        JsonNode byWorkshop = json("GET", "/api/v1/platform/hierarchy?search=Workshop", plat, null, null);
        assertTrue(byWorkshop.toString().contains("Workshop A"), byWorkshop.toString());

        JsonNode tech = createTechnician(tokenOf("admin.a@truereport.test"), "search");
        JsonNode byAccount = json("GET",
                "/api/v1/platform/hierarchy?search=" + tech.get("userId").asText().substring(0, 6),
                plat, null, null);
        // Account search matches on email/display/role (not id): use the email fragment.
        JsonNode byEmail = json("GET", "/api/v1/platform/hierarchy?search=" + email("search"), plat, null, null);
        assertTrue(byEmail.toString().contains(email("search")), byEmail.toString());
        assertTrue(byEmail.toString().contains("q***@truereport.test"), "masked email present");

        String detail = raw("GET", "/api/v1/platform/workshops/" + workshopAId + "/hierarchy",
                plat, null, null).getBody();
        assertTrue(detail.contains("Workshop A"), detail);
        assertTrue(detail.contains(email("search")), detail);
    }

    @Test
    void createUserChainGuardsAndIdempotency() {
        setupWorkshops();
        String plat = tokenOf("platform@truereport.test");
        String wsA = tokenOf("admin.a@truereport.test");

        // Role chain: platform may only create WORKSHOP_ADMIN.
        expectStatus("ROLE_NOT_PERMITTED", 403, () -> raw("POST", "/api/v1/platform/users", plat,
                Map.of("email", email("role"), "displayName", "X", "temporaryPassword", PW,
                        "role", "TECHNICIAN", "workshopId", workshopAId), "hier-role-" + RUN));
        // Unknown role enum → 400 INVALID_ROLE.
        expectStatus("INVALID_ROLE", 400, () -> raw("POST", "/api/v1/platform/users", plat,
                Map.of("email", email("badrole"), "displayName", "X", "temporaryPassword", PW,
                        "role", "SUPERUSER", "workshopId", workshopAId), "hier-badrole-" + RUN));
        // Unknown workshop → 404.
        expectStatus("NOT_FOUND", 404, () -> raw("POST", "/api/v1/platform/users", plat,
                Map.of("email", email("nowshop"), "displayName", "X", "temporaryPassword", PW,
                        "role", "WORKSHOP_ADMIN", "workshopId", UUID.randomUUID().toString()),
                "hier-nowshop-" + RUN));
        // Weak temporary password → policy 422.
        expectStatus("PASSWORD_POLICY_VIOLATION", 422, () -> raw("POST", "/api/v1/platform/users", plat,
                Map.of("email", email("weak"), "displayName", "X", "temporaryPassword", "alllowercase1!",
                        "role", "WORKSHOP_ADMIN", "workshopId", workshopAId), "hier-weak-" + RUN));
        // Workshop admin cannot use the platform creation surface (route role guard).
        expectStatus("FORBIDDEN", 403, () -> raw("POST", "/api/v1/platform/users", wsA,
                Map.of("email", email("wscreate"), "displayName", "X", "temporaryPassword", PW,
                        "role", "WORKSHOP_ADMIN", "workshopId", workshopAId), "hier-ws-" + RUN));

        JsonNode created = createWorkshopAdminB(plat, "main");
        assertEquals("WORKSHOP_ADMIN", created.get("role").asText());
        assertEquals(workshopBId, created.get("workshopId").asText());

        // Duplicate email (new key) → 409 EMAIL_EXISTS.
        expectStatus("EMAIL_EXISTS", 409, () -> raw("POST", "/api/v1/platform/users", plat,
                Map.of("email", email("main"), "displayName", "Dup", "temporaryPassword", PW,
                        "role", "WORKSHOP_ADMIN", "workshopId", workshopBId),
                "hier-dup-" + RUN));

        // Idempotent replay: same key + same payload returns the same account.
        JsonNode replay = json("POST", "/api/v1/platform/users", plat, Map.of(
                "email", email("main"), "displayName", "Hier Admin main", "temporaryPassword", PW,
                "role", "WORKSHOP_ADMIN", "workshopId", workshopBId), "hier-wa-main-" + RUN);
        assertEquals(created.get("userId").asText(), replay.get("userId").asText());

        // Same key, different payload → 409 IDEMPOTENCY_KEY_REUSED.
        expectStatus("IDEMPOTENCY_KEY_REUSED", 409, () -> raw("POST", "/api/v1/platform/users", plat,
                Map.of("email", email("other"), "displayName", "Other", "temporaryPassword", PW,
                        "role", "WORKSHOP_ADMIN", "workshopId", workshopBId), "hier-wa-main-" + RUN));

        Integer dupes = jdbc.queryForObject(
                "SELECT COUNT(*) FROM users WHERE email_normalized = ?",
                Integer.class, email("main"));
        assertEquals(1, dupes == null ? 0 : dupes, "replay must not duplicate the account");

        Integer audits = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code = 'ACCOUNT_CREATED' AND entity_id = ?",
                Integer.class, created.get("userId").asText());
        assertEquals(1, audits == null ? 0 : audits);
    }

    @Test
    void technicianLifecycleAndStaffSurface() {
        setupWorkshops();
        String wsA = tokenOf("admin.a@truereport.test");
        String plat = tokenOf("platform@truereport.test");

        JsonNode tech = createTechnician(wsA, "life");
        String techId = tech.get("userId").asText();
        assertEquals("TECHNICIAN", tech.get("role").asText());
        assertEquals(workshopAId, tech.get("workshopId").asText());

        // Duplicate email in same workshop → 409.
        expectStatus("EMAIL_EXISTS", 409, () -> raw("POST", "/api/v1/workshop/technicians", wsA,
                Map.of("email", email("life"), "displayName", "Dup", "initialPassword", PW),
                "hier-techdup-" + RUN));

        // Idempotent replay returns the same technician.
        JsonNode replay = json("POST", "/api/v1/workshop/technicians", wsA, Map.of(
                "email", email("life"), "displayName", "Hier Tech life", "initialPassword", PW),
                "hier-tech-life-" + RUN);
        assertEquals(techId, replay.get("userId").asText());

        // Platform admin cannot create technicians (workshop derived from caller).
        expectStatus("FORBIDDEN", 403, () -> raw("POST", "/api/v1/workshop/technicians", plat,
                Map.of("email", email("plattech"), "displayName", "X", "initialPassword", PW),
                "hier-plattech-" + RUN));

        // Staff list contains the technician (masked email) for the workshop admin only.
        String staff = raw("GET", "/api/v1/workshop/staff", wsA, null, null).getBody();
        assertTrue(staff.contains("Hier Tech life"), staff);
        assertTrue(staff.contains("q***@truereport.test"), staff);
        expectStatus("FORBIDDEN", 403,
                () -> raw("GET", "/api/v1/workshop/staff", plat, null, null));

        // Workshop-admin password reset works for own technician, 404 cross-workshop.
        ResponseEntity<String> reset = raw("POST",
                "/api/v1/workshop/technicians/" + techId + "/password-reset", wsA,
                Map.of("newPassword", "ResetByAdmin#2026!"), "hier-reset-" + RUN);
        assertEquals(200, reset.getStatusCode().value());
        JsonNode resetLogin = json("POST", "/api/v1/auth/login", null,
                Map.of("email", email("life"), "password", "ResetByAdmin#2026!"), null);
        assertNotNull(resetLogin.get("accessToken"));

        String wsB = tokenOf("admin.b@truereport.test");
        expectStatus("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/workshop/technicians/" + techId + "/password-reset", wsB,
                Map.of("newPassword", "CrossScope#2026!"), "hier-resetx-" + RUN));

        // Staff disable/reactivate round trip.
        String disabled = raw("POST", "/api/v1/workshop/technicians/" + techId + "/disable",
                wsA, Map.of("reason", "fulltest probe"), null).getBody();
        assertTrue(disabled.contains("DISABLED"), disabled);
        // Disabled membership: login resolves no active workshop → 403.
        expectStatus("NO_WORKSHOP_MEMBERSHIP", 403, () -> raw("POST", "/api/v1/auth/login", null,
                Map.of("email", email("life"), "password", "ResetByAdmin#2026!"), null));
        String active = raw("POST", "/api/v1/workshop/technicians/" + techId + "/reactivate",
                wsA, Map.of("reason", "fulltest probe"), null).getBody();
        assertTrue(active.contains("ACTIVE"), active);
    }

    @Test
    void disableReactivateAndTransferGuards() {
        setupWorkshops();
        String plat = tokenOf("platform@truereport.test");
        String wsA = tokenOf("admin.a@truereport.test");
        JsonNode tech = createTechnician(wsA, "move");
        String techId = tech.get("userId").asText();

        // Platform password reset refuses technicians (strict chain A1).
        expectStatus("ROLE_NOT_PERMITTED", 403, () -> raw("POST",
                "/api/v1/platform/users/" + techId + "/password-reset", plat,
                Map.of("newPassword", "PlatformReset#2026!"), "hier-preset-" + RUN));

        // Disable already-disabled → 409 ACCOUNT_NOT_ACTIVE; reactivate active → ACCOUNT_NOT_DISABLED.
        raw("POST", "/api/v1/platform/users/" + techId + "/disable", plat,
                Map.of("reason", "fulltest"), null);
        expectStatus("ACCOUNT_NOT_ACTIVE", 409, () -> raw("POST",
                "/api/v1/platform/users/" + techId + "/disable", plat,
                Map.of("reason", "again"), null));
        // Role guard fires before the status guard for technicians.
        expectStatus("ROLE_NOT_PERMITTED", 403, () -> raw("POST",
                "/api/v1/platform/users/" + techId + "/password-reset", plat,
                Map.of("newPassword", "PlatformReset#2026!"), "hier-preset2-" + RUN));
        raw("POST", "/api/v1/platform/users/" + techId + "/reactivate", plat,
                Map.of("reason", "fulltest"), null);
        expectStatus("ACCOUNT_NOT_DISABLED", 409, () -> raw("POST",
                "/api/v1/platform/users/" + techId + "/reactivate", plat,
                Map.of("reason", "again"), null));

        // Transfer guards.
        expectStatus("ALREADY_IN_WORKSHOP", 409, () -> raw("POST",
                "/api/v1/platform/users/" + techId + "/transfer", plat,
                Map.of("workshopId", workshopAId, "reason", "same"), null));

        JsonNode moved = json("POST", "/api/v1/platform/users/" + techId + "/transfer", plat,
                Map.of("workshopId", workshopBId, "reason", "fulltest move"), null);
        assertEquals(workshopBId, moved.get("workshopId").asText());

        // Existing membership in target → 409 MEMBERSHIP_EXISTS (seed a second membership in A).
        memberships.save(new WorkshopMembership(
                UUID.fromString(workshopAId), UUID.fromString(techId),
                com.truereport.tenancy.WorkshopRole.TECHNICIAN, false));
        expectStatus("MEMBERSHIP_EXISTS", 409, () -> raw("POST",
                "/api/v1/platform/users/" + techId + "/transfer", plat,
                Map.of("workshopId", workshopAId, "reason", "back"), null));

        // Platform admins cannot be transferred.
        String platId = login("platform@truereport.test").get("user").get("id").asText();
        expectStatus("PLATFORM_ADMIN_TRANSFER", 409, () -> raw("POST",
                "/api/v1/platform/users/" + platId + "/transfer", plat,
                Map.of("workshopId", workshopAId, "reason", "probe"), null));

        // Last workshop admin guards (Workshop B seed has exactly one active admin + ours =
        // 2 after createWorkshopAdminB; disable both others is destructive — instead pin the
        // guard deterministically: disable admin.b only when he is the sole active admin).
        Integer bAdmins = jdbc.queryForObject(
                "SELECT COUNT(*) FROM workshop_memberships m JOIN workshops w ON w.id = m.workshop_id "
                        + "WHERE w.name = 'Workshop B' AND m.member_role = 'WORKSHOP_ADMIN' AND m.status = 'ACTIVE'",
                Integer.class);
        if (bAdmins != null && bAdmins == 1) {
            expectStatus("LAST_WORKSHOP_ADMIN", 409, () -> raw("POST",
                    "/api/v1/platform/users/" + adminBId + "/disable", plat,
                    Map.of("reason", "fulltest guard"), null));
            expectStatus("LAST_WORKSHOP_ADMIN", 409, () -> raw("POST",
                    "/api/v1/platform/users/" + adminBId + "/transfer", plat,
                    Map.of("workshopId", workshopAId, "reason", "fulltest guard"), null));
        }
    }

    @Test
    void auditEventsListAndExport() {
        setupWorkshops();
        String plat = tokenOf("platform@truereport.test");

        ResponseEntity<String> csv = raw("GET",
                "/api/v1/platform/audit-events/export?format=csv",
                plat, null, null);
        assertEquals(200, csv.getStatusCode().value());
        assertTrue(csv.getHeaders().getContentType().toString().contains("text/csv"));
        assertTrue(csv.getBody().contains("action") || csv.getBody().contains("AUDIT"),
                csv.getBody().substring(0, Math.min(300, csv.getBody().length())));

        ResponseEntity<String> jsonExport = raw("GET",
                "/api/v1/platform/audit-events/export?format=json",
                plat, null, null);
        assertTrue(jsonExport.getHeaders().getContentType().toString().contains("application/json"));

        // The exports above wrote AUDIT_EVENTS_EXPORTED rows into
        // platform_audit_events (audited by the export endpoint itself).
        String list = raw("GET",
                "/api/v1/platform/audit-events?action=AUDIT_EVENTS_EXPORTED&limit=25",
                plat, null, null).getBody();
        assertTrue(list.contains("AUDIT_EVENTS_EXPORTED"),
                list.length() > 400 ? list.substring(0, 400) : list);
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String id : createdUserIds) {
                    jdbc.update("DELETE FROM account_idempotency_keys "
                            + "WHERE actor_user_id = UNHEX(REPLACE(?, '-', '')) "
                            + "OR user_id = UNHEX(REPLACE(?, '-', ''))", id, id);
                    jdbc.update("DELETE FROM platform_audit_events "
                            + "WHERE actor_user_id = ? OR entity_id = ?", id, id);
                    jdbc.update("DELETE FROM audit_events "
                            + "WHERE actor_user_id = UNHEX(REPLACE(?, '-', '')) "
                            + "OR entity_id = UNHEX(REPLACE(?, '-', ''))", id, id);
                    jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))", id);
                    jdbc.update("DELETE FROM workshop_memberships WHERE user_id = UNHEX(REPLACE(?, '-', ''))", id);
                    jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", id);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
        createdUserIds.clear();
    }
}
