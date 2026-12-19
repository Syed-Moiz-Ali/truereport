package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.TranslationGate;
import com.truereport.support.TestCredentials;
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

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FIX.2 / D-FF-02: a Platform Admin can create a second Platform Admin
 * (audited PLATFORM_ADMIN_CREATED), the new admin can sign in, and the last
 * active Platform Admin cannot be disabled. TPL1-02/Q139: platform OWNERs
 * publish global templates directly (no maker-checker request), and the
 * pending-approval inbox no longer sees a directly published template.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.review.gate=off",
})
class PlatformAdminApprovalTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String B_EMAIL = "fix2.platform.b." + RUN + "@truereport.test";
    private static final String B_PW = "Fix2AdminB#12345";
    private static final String TEMPLATE_CODE = "F2TPL-" + RUN;

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private TranslationGate translationGate;

    @LocalServerPort
    private int port;

    private String createdAdminId;
    private String templateId;
    private String versionId;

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

    private ResponseEntity<String> postRaw(String path, String token, Object body, String idem) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        if (idem != null) req.header("Idempotency-Key", idem);
        if (body != null) req.body(body);
        return req.retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, String token, Object body, String idem) {
        String out = postRaw(path, token, body, idem).getBody();
        return out == null || out.isBlank() ? null : read(out);
    }

    private void put(String path, String token, Object body) {
        var req = client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        req.body(body).retrieve().toEntity(String.class);
    }

    private ResponseEntity<String> patchRaw(String path, String token, Object body) {
        var req = client().patch().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        return req.body(body).retrieve().toEntity(String.class);
    }

    private JsonNode get(String path, String token) {
        var req = client().get().uri(path);
        if (token != null) req.header("Authorization", "Bearer " + token);
        return read(req.retrieve().body(String.class));
    }

    private JsonNode loginJson(String email, String password) {
        return post("/api/v1/auth/login", null, Map.of("email", email, "password", password), null);
    }

    private String login(String email, String password) {
        return loginJson(email, password).get("accessToken").asText();
    }

    @Test
    void secondAdminApprovesTemplateAndLastAdminGuardHolds() {
        JsonNode loginA = loginJson("platform@truereport.test", TestCredentials.devSeedPassword());
        String tokenA = loginA.get("accessToken").asText();
        String adminAId = loginA.get("user").get("id").asText();

        // --- Create second platform admin ---------------------------------
        ResponseEntity<String> createdResp = postRaw("/api/v1/platform/admins", tokenA, Map.of(
                "email", B_EMAIL,
                "displayName", "FIX2 Platform Admin B",
                "temporaryPassword", B_PW), "fix2-pa-" + RUN);
        assertEquals(201, createdResp.getStatusCode().value());
        assertFalse(createdResp.getBody().contains(B_PW), "response must never contain the password");
        JsonNode created = read(createdResp.getBody());
        createdAdminId = created.get("userId").asText();
        assertEquals("PLATFORM_OWNER", created.get("role").asText());
        assertEquals("OWNER", created.get("platformRole").asText());
        assertEquals("ACTIVE", created.get("status").asText());
        assertEquals(1, jdbc.queryForObject(
                "SELECT platform_admin FROM users WHERE email_normalized = ?",
                Integer.class, B_EMAIL));
        Integer auditRows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code = 'PLATFORM_ADMIN_CREATED' "
                        + "AND entity_id = ?",
                Integer.class, createdAdminId);
        assertTrue(auditRows != null && auditRows >= 1, "PLATFORM_ADMIN_CREATED audit event must exist");

        // Duplicate -> 409 EMAIL_EXISTS.
        try {
            postRaw("/api/v1/platform/admins", tokenA, Map.of(
                    "email", B_EMAIL,
                    "displayName", "Duplicate B",
                    "temporaryPassword", B_PW), "fix2-pa-dup-" + RUN);
            fail("duplicate platform admin email must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(409, e.getStatusCode().value());
            assertTrue(e.getResponseBodyAsString().contains("EMAIL_EXISTS"), e.getResponseBodyAsString());
        }

        // Weak password -> existing policy (422 PASSWORD_POLICY_VIOLATION), no user created.
        String weakEmail = "fix2.pa.weak." + RUN + "@truereport.test";
        try {
            postRaw("/api/v1/platform/admins", tokenA, Map.of(
                    "email", weakEmail,
                    "displayName", "Weak B",
                    "temporaryPassword", "fix2admin12345"), "fix2-pa-weak-" + RUN);
            fail("weak temporary password must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value());
            assertTrue(e.getResponseBodyAsString().contains("PASSWORD_POLICY_VIOLATION"),
                    e.getResponseBodyAsString());
        }
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM users WHERE email_normalized = ?", Integer.class, weakEmail));

        // Non-platform-admins cannot use the surface at all.
        String workshopToken = login("admin.a@truereport.test", TestCredentials.devSeedPassword());
        try {
            postRaw("/api/v1/platform/admins", workshopToken, Map.of(
                    "email", "fix2.pa.forbidden." + RUN + "@truereport.test",
                    "displayName", "Forbidden",
                    "temporaryPassword", B_PW), "fix2-pa-forbidden-" + RUN);
            fail("workshop admin must not create platform admins");
        } catch (HttpClientErrorException e) {
            assertEquals(403, e.getStatusCode().value());
        }
        try {
            get("/api/v1/platform/admins", workshopToken);
            fail("workshop admin must not list platform admins");
        } catch (HttpClientErrorException e) {
            assertEquals(403, e.getStatusCode().value());
        }

        // --- B signs in as platform OWNER (M2-01 claim) and sees the list --
        JsonNode loginB = loginJson(B_EMAIL, B_PW);
        String tokenB = loginB.get("accessToken").asText();
        assertTrue(loginB.get("user").get("platformAdmin").asBoolean());
        JsonNode admins = get("/api/v1/platform/admins", tokenB);
        assertTrue(admins.isArray());
        boolean sawB = false;
        for (JsonNode admin : admins) {
            if (B_EMAIL.equals(admin.get("email").asText())) {
                sawB = true;
                assertEquals("PLATFORM_OWNER", admin.get("role").asText());
                assertEquals("OWNER", admin.get("platformRole").asText());
            }
        }
        assertTrue(sawB, "B must appear in the platform admins list");

        // --- Template: an OWNER creates, edits and publishes ----------------
        List<Map<String, Object>> seededItems = jdbc.queryForList("""
                SELECT piv.id AS item_version_id, pi.category_id AS category_id
                FROM platform_item_versions piv
                JOIN platform_items pi ON pi.id = piv.item_id
                WHERE piv.status = 'PUBLISHED' AND pi.status = 'PUBLISHED'
                ORDER BY pi.category_id, pi.stable_code
                LIMIT 1
                """);
        assertFalse(seededItems.isEmpty(), "At least one published master item must exist");
        String itemVersionId = seededItems.get(0).get("item_version_id").toString();
        String categoryId = seededItems.get(0).get("category_id").toString();

        JsonNode template = post("/api/v1/platform/master/templates", tokenA, Map.of(
                "code", TEMPLATE_CODE,
                "name", "FIX2 Template " + RUN,
                "description", "FIX.2 governance proof",
                "translations", Map.of(
                        "name", Map.of("ar", "قالب FIX2"),
                        "description", Map.of("ar", "وصف FIX2"))), null);
        templateId = template.get("id").asText();
        versionId = template.get("versions").get(0).get("id").asText();
        assertNotNull(versionId);

        put("/api/v1/platform/master/templates/" + templateId + "/versions/" + versionId + "/categories",
                tokenA, Map.of("categories", List.of(Map.of(
                        "categoryId", categoryId, "included", true, "sortOrder", 0))));
        put("/api/v1/platform/master/templates/" + templateId + "/versions/" + versionId + "/items",
                tokenA, Map.of("items", List.of(Map.of(
                        "categoryId", categoryId, "itemVersionId", itemVersionId,
                        "included", true, "sortOrder", 0))));

        for (String lang : translationGate.liveExtendedLanguages()) {
            for (String field : List.of("name", "description")) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                        VALUES (?, 'TEMPLATE', ?, ?, ?, 'Localized FIX2', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized FIX2', updated_at = CURRENT_TIMESTAMP
                        """, UUID.randomUUID().toString(), templateId, field, lang);
            }
        }

        // --- Q139 (TPL1-02): an OWNER publishes global templates directly ---
        post("/api/v1/platform/master/templates/" + templateId + "/versions/" + versionId + "/publish",
                tokenA, null, null);
        assertEquals("PUBLISHED", jdbc.queryForObject(
                "SELECT status FROM platform_template_versions WHERE id = ?", String.class, versionId));
        assertEquals("ACTIVE", jdbc.queryForObject(
                "SELECT status FROM platform_templates WHERE id = ?", String.class, templateId));
        assertEquals(versionId, jdbc.queryForObject(
                "SELECT current_published_version_id FROM platform_templates WHERE id = ?",
                String.class, templateId));

        // Direct publish leaves no pending request: the inbox filter never lists it.
        JsonNode pending = get("/api/v1/platform/master/templates?status=PENDING_APPROVAL", tokenA);
        for (JsonNode entry : pending) {
            assertFalse(templateId.equals(entry.get("id").asText()),
                    "direct publish must not leave a pending approval entry");
        }
        // TPL3-02: the filter now spans both axes - template ACTIVE and version
        // PUBLISHED both match the published template (previously 400).
        for (String status : List.of("ACTIVE", "PUBLISHED", "DRAFT", "RETIRED")) {
            JsonNode filtered = get("/api/v1/platform/master/templates?status=" + status, tokenA);
            boolean listed = false;
            for (JsonNode entry : filtered) {
                listed |= templateId.equals(entry.get("id").asText());
            }
            if (List.of("ACTIVE", "PUBLISHED").contains(status)) {
                assertTrue(listed, status + " must list the published template");
            } else {
                assertFalse(listed, status + " must not list the published template");
            }
        }
        try {
            get("/api/v1/platform/master/templates?status=BOGUS", tokenA);
            fail("unsupported status filter must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(400, e.getStatusCode().value());
            assertTrue(e.getResponseBodyAsString().contains("INVALID_STATUS_FILTER"),
                    e.getResponseBodyAsString());
        }

        // A second OWNER can publish the next version too: the governance row
        // is the role, not one specific admin.
        post("/api/v1/platform/master/templates/" + templateId + "/versions", tokenB, null, null);
        String version2Id = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions WHERE template_id = ? AND status = 'DRAFT'",
                String.class, templateId);
        JsonNode publishedAgain = post(
                "/api/v1/platform/master/templates/" + templateId + "/versions/" + version2Id + "/publish",
                tokenB, null, null);
        assertEquals("ACTIVE", publishedAgain.get("status").asText());
        assertEquals(version2Id, publishedAgain.get("currentPublishedVersionId").asText());

        // --- LAST_PLATFORM_ADMIN guard -------------------------------------
        // Make A the only ACTIVE platform admin, then try to disable A.
        jdbc.update("UPDATE users SET status = 'DISABLED' "
                + "WHERE platform_admin = 1 AND email_normalized <> 'platform@truereport.test'");
        try {
            patchRaw("/api/v1/platform/admins/" + adminAId + "/disable", tokenA,
                    Map.of("reason", "FIX.2 last-admin guard probe"));
            fail("disabling the last platform admin must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(409, e.getStatusCode().value());
            assertTrue(e.getResponseBodyAsString().contains("LAST_PLATFORM_ADMIN"),
                    e.getResponseBodyAsString());
        }
        assertEquals("ACTIVE", jdbc.queryForObject(
                "SELECT status FROM users WHERE email_normalized = 'platform@truereport.test'",
                String.class));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                // Restore any seeded platform admins the guard probe disabled.
                jdbc.update("UPDATE users SET status = 'ACTIVE' "
                        + "WHERE platform_admin = 1 AND email_normalized <> ?", B_EMAIL);
                if (templateId != null) {
                    List<String> versionIds = jdbc.queryForList(
                            "SELECT id FROM platform_template_versions WHERE template_id = ?",
                            String.class, templateId);
                    for (String vid : versionIds) {
                        jdbc.update("DELETE FROM platform_change_requests "
                                + "WHERE entity_type = 'TEMPLATE_VERSION' AND entity_id = ?", vid);
                        jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?", vid);
                        jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?", vid);
                        jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", vid);
                    }
                    jdbc.update("UPDATE platform_templates SET current_published_version_id = NULL WHERE id = ?",
                            templateId);
                    jdbc.update("DELETE FROM platform_template_versions WHERE template_id = ?", templateId);
                    jdbc.update("DELETE FROM content_translation "
                            + "WHERE entity_type = 'TEMPLATE' AND entity_id = ?", templateId);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", templateId);
                    jdbc.update("DELETE FROM platform_templates WHERE id = ?", templateId);
                }
                if (createdAdminId != null) {
                    String hex = createdAdminId.replace("-", "").toUpperCase();
                    jdbc.update("DELETE FROM account_idempotency_keys WHERE HEX(actor_user_id) = ?", hex);
                    jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ? OR entity_id = ?",
                            createdAdminId, createdAdminId);
                    jdbc.update("DELETE FROM audit_events WHERE HEX(actor_user_id) = ? OR HEX(entity_id) = ?",
                            hex, hex);
                    jdbc.update("DELETE FROM refresh_tokens WHERE HEX(user_id) = ?", hex);
                    jdbc.update("DELETE FROM users WHERE email_normalized = ?", B_EMAIL);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
