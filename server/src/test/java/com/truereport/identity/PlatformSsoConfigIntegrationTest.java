package com.truereport.identity;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.identity.api.SsoConfigDtos;
import com.truereport.shared.security.SecretCipher;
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
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M5-01 end to end: the platform SSO config API stores the client secret
 * encrypted (never plaintext, never echoed), validates the issuer, and honours
 * the §J matrix (OWNER writes; every platform sub-role reads masked).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class PlatformSsoConfigIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String SECRET = "idp-client-secret-" + RUN;

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private UserRepository users;
    @Autowired
    private PasswordEncoder passwordEncoder;
    @Autowired
    private SecretCipher cipher;

    @LocalServerPort
    private int port;

    private final List<UUID> organisationIds = new ArrayList<>();
    private final List<UUID> createdUserIds = new ArrayList<>();

    private record HttpResult(int status, com.fasterxml.jackson.databind.JsonNode body, String raw) {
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

    private com.fasterxml.jackson.databind.JsonNode parse(String body) {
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
                Map.of("email", email, "password", TestCredentials.devSeedPassword()));
        assertEquals(200, login.status(), login.raw());
        return login.body().get("accessToken").asText();
    }

    private String tokenForRole(String platformRole) {
        String email = "m501." + platformRole.toLowerCase() + "." + RUN + "@truereport.test";
        User user = new User(email,
                passwordEncoder.encode(TestCredentials.devSeedPassword()), "M5-01 " + platformRole);
        user.setStatus(UserStatus.ACTIVE);
        user.setPlatformRole(platformRole);
        user = users.save(user);
        createdUserIds.add(user.getId());
        return tokenOf(email);
    }

    private UUID insertOrganisation() {
        UUID id = UUID.randomUUID();
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        jdbc.update("INSERT INTO organisations "
                        + "(id,name,slug,status,timezone,created_at,updated_at) "
                        + "VALUES (UNHEX(REPLACE(?, '-', '')), ?, ?, 'ACTIVE', 'Asia/Dubai', "
                        + "UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))",
                id.toString(), "M5-01 Org " + suffix, "m501-" + RUN + "-" + suffix);
        organisationIds.add(id);
        return id;
    }

    private int count(String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    @AfterEach
    void cleanup() {
        try {
            for (UUID id : organisationIds) {
                jdbc.update("DELETE FROM organisation_sso_configs "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", id.toString());
                jdbc.update("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
            }
            for (UUID id : createdUserIds) {
                // Login created a refresh-token family for the seeded platform users.
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                        id.toString());
                jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", id.toString());
            }
        } finally {
            organisationIds.clear();
            createdUserIds.clear();
        }
    }

    private static Map<String, Object> payload(String issuer, String secret, boolean enabled) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("issuerUrl", issuer);
        body.put("clientId", "tr-client-" + RUN);
        if (secret != null) {
            body.put("clientSecret", secret);
        }
        body.put("scopes", "openid,email");
        body.put("enabled", enabled);
        return body;
    }

    private String ssoPath(UUID organisationId) {
        return "/api/v1/platform/organisations/" + organisationId + "/sso";
    }

    @Test
    void ownerUpsertsReadsDisablesAndSecretStaysEncrypted() {
        UUID orgId = insertOrganisation();
        String owner = tokenOf("platform@truereport.test");

        assertEquals(404, call("GET", ssoPath(orgId), owner, null).status());

        HttpResult created = call("PUT", ssoPath(orgId), owner,
                payload("https://idp.example.com/tenant", SECRET, true));
        assertEquals(200, created.status(), created.raw());
        assertEquals("OIDC", created.body().get("providerType").asText());
        assertEquals("********", created.body().get("clientSecretMasked").asText());
        assertEquals("openid email", created.body().get("scopes").asText());
        assertTrue(created.body().get("enabled").asBoolean());
        assertFalse(created.body().get("jitProvisioning").asBoolean());
        assertFalse(created.raw().contains(SECRET), "response must never echo the secret");

        // Encrypted at rest: the stored bytes are ciphertext that decrypts back.
        byte[] stored = jdbc.queryForObject(
                "SELECT client_secret_enc FROM organisation_sso_configs "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))",
                byte[].class, orgId.toString());
        assertNotNull(stored);
        assertNotEquals(SECRET, new String(stored, java.nio.charset.StandardCharsets.UTF_8));
        assertFalse(new String(stored, java.nio.charset.StandardCharsets.UTF_8).contains(SECRET));
        assertEquals(SECRET, cipher.decrypt(stored));

        // Audit recorded the change without the secret.
        String audit = jdbc.queryForObject(
                "SELECT after_json FROM platform_audit_events "
                        + "WHERE action_code = 'SSO_CONFIG_UPDATED' AND entity_id = ?",
                String.class, orgId.toString());
        assertNotNull(audit);
        assertFalse(audit.contains(SECRET), audit);

        // Idempotent upsert: a second PUT without the secret keeps it and the row.
        HttpResult updated = call("PUT", ssoPath(orgId), owner,
                payload("https://idp.example.com/v2", null, true));
        assertEquals(200, updated.status(), updated.raw());
        assertEquals("https://idp.example.com/v2", updated.body().get("issuerUrl").asText());
        assertEquals("********", updated.body().get("clientSecretMasked").asText());
        assertEquals(1, count("SELECT COUNT(*) FROM organisation_sso_configs "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString()));
        byte[] kept = jdbc.queryForObject(
                "SELECT client_secret_enc FROM organisation_sso_configs "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))",
                byte[].class, orgId.toString());
        assertEquals(SECRET, cipher.decrypt(kept));

        assertEquals(204, call("DELETE", ssoPath(orgId), owner, null).status());
        HttpResult disabled = call("GET", ssoPath(orgId), owner, null);
        assertEquals(200, disabled.status(), disabled.raw());
        assertFalse(disabled.body().get("enabled").asBoolean());
        assertFalse(disabled.body().get("disabledAt").isNull());
        // DELETE is idempotent (already disabled: still 204, still one row).
        assertEquals(204, call("DELETE", ssoPath(orgId), owner, null).status());
        assertEquals(1, count("SELECT COUNT(*) FROM organisation_sso_configs "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString()));
    }

    @Test
    void issuerValidationRejectsHttpAndMalformed() {
        UUID orgId = insertOrganisation();
        String owner = tokenOf("platform@truereport.test");

        for (String invalid : new String[]{"http://idp.example.com", "https://", "not a url"}) {
            HttpResult result = call("PUT", ssoPath(orgId), owner,
                    payload(invalid, SECRET, false));
            assertEquals(422, result.status(), invalid + " -> " + result.raw());
            assertEquals("SSO_ISSUER_INVALID", result.body().get("code").asText());
            assertEquals("issuerUrl",
                    result.body().get("errors").get(0).get("field").asText());
        }
        assertEquals(0, count("SELECT COUNT(*) FROM organisation_sso_configs "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString()));
    }

    @Test
    void enablingWithoutStoredSecretIsRejected() {
        UUID orgId = insertOrganisation();
        String owner = tokenOf("platform@truereport.test");

        HttpResult result = call("PUT", ssoPath(orgId), owner,
                payload("https://idp.example.com", null, true));
        assertEquals(422, result.status(), result.raw());
        assertEquals("SSO_SECRET_REQUIRED", result.body().get("code").asText());
        assertEquals(0, count("SELECT COUNT(*) FROM organisation_sso_configs "
                + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId.toString()));

        // A disabled config without a secret is fine; enabling it afterwards is not.
        assertEquals(200, call("PUT", ssoPath(orgId), owner,
                payload("https://idp.example.com", null, false)).status());
        assertEquals(422, call("PUT", ssoPath(orgId), owner,
                payload("https://idp.example.com", null, true)).status());
    }

    @Test
    void roleMatrixOwnerWritesAllPlatformSubRolesReadMasked() {
        UUID orgId = insertOrganisation();
        String owner = tokenOf("platform@truereport.test");
        String billing = tokenForRole("BILLING");
        String support = tokenForRole("SUPPORT_RO");

        assertEquals(200, call("PUT", ssoPath(orgId), owner,
                payload("https://idp.example.com", SECRET, false)).status());

        for (String token : new String[]{billing, support}) {
            assertEquals(403, call("PUT", ssoPath(orgId), token,
                    payload("https://idp.example.com", SECRET, false)).status());
            assertEquals(403, call("DELETE", ssoPath(orgId), token, null).status());
            HttpResult read = call("GET", ssoPath(orgId), token, null);
            assertEquals(200, read.status(), read.raw());
            assertEquals(SsoConfigDtos.MASKED_SECRET,
                    read.body().get("clientSecretMasked").asText());
            assertFalse(read.raw().contains(SECRET));
        }
    }
}
