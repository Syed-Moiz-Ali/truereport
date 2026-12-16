package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import jakarta.mail.Message;
import jakarta.mail.Session;
import jakarta.mail.internet.MimeMessage;
import jakarta.mail.internet.MimeMultipart;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Properties;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M0-06 (spec §L test 3): forgot-password backend. Request is neutral
 * (202 {} for known and unknown emails, mail only for a found ACTIVE
 * user); a new request invalidates the previous live token; reset is
 * single-use, expires after 30 minutes, enforces the existing password
 * policy (422), and revokes every session (old access token 401s via
 * CurrentUserService's active-session check). Mail is captured from the
 * mocked JavaMailSender — no token/email/password is ever logged.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        // The mocked JavaMailSender would break MailHealthContributor at boot.
        "management.health.mail.enabled=false",
})
class PasswordResetIntegrationTest {

    private static final String OLD_PASSWORD = "ResetStart#1234";
    private static final String NEW_PASSWORD = "ResetDone#5678";

    @MockitoBean
    private JavaMailSender mailSender;

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private jakarta.persistence.EntityManager entityManager;
    @Autowired
    private org.springframework.transaction.support.TransactionTemplate transactionTemplate;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> createdUserIds = new ArrayList<>();
    private final List<String> createdWorkshopIds = new ArrayList<>();
    private String platformToken;
    private String email;
    private String userId;

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private ResponseEntity<String> call(String method, String path, String token, Object body) {
        if ("GET".equals(method)) {
            var req = client().get().uri(path);
            if (token != null) req.header("Authorization", "Bearer " + token);
            return req.retrieve().onStatus(status -> true, (request, response) -> {
            }).toEntity(String.class);
        }
        var req = ("PUT".equals(method)
                ? client().put().uri(path)
                : client().post().uri(path)).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        if (body != null) req.body(body);
        return req.retrieve().onStatus(status -> true, (request, response) -> {
        }).toEntity(String.class);
    }

    private JsonNode json(ResponseEntity<String> resp) {
        try {
            return objectMapper.readTree(resp.getBody());
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private JsonNode loginJson(String loginEmail, String password) {
        ResponseEntity<String> resp = call("POST", "/api/v1/auth/login", null,
                Map.of("email", loginEmail, "password", password));
        assertEquals(200, resp.getStatusCode().value(), resp.getBody());
        return json(resp);
    }

    @BeforeEach
    void fixture() {
        Mockito.when(mailSender.createMimeMessage())
                .thenAnswer(inv -> new MimeMessage(Session.getInstance(new Properties())));
        platformToken = loginJson("platform@truereport.test",
                TestCredentials.devSeedPassword()).get("accessToken").asText();

        String run = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        ResponseEntity<String> ws = call("POST", "/api/v1/platform/workshops", platformToken,
                Map.of("name", "PW Reset WS " + run,
                        "contactEmail", "pwreset-ws-" + run + "@truereport.test"));
        assertEquals(201, ws.getStatusCode().value(), ws.getBody());
        String workshopId = json(ws).get("id").asText();
        createdWorkshopIds.add(workshopId);

        email = "pwreset-" + run + "@truereport.test";
        Map<String, Object> createUser = new LinkedHashMap<>();
        createUser.put("email", email);
        createUser.put("displayName", "PW Reset User " + run);
        createUser.put("temporaryPassword", OLD_PASSWORD);
        createUser.put("role", "WORKSHOP_ADMIN");
        createUser.put("workshopId", workshopId);
        ResponseEntity<String> created = client().post().uri("/api/v1/platform/users")
                .contentType(MediaType.APPLICATION_JSON)
                .header("Authorization", "Bearer " + platformToken)
                .header("Idempotency-Key", "pwreset-" + run)
                .body(createUser)
                .retrieve().onStatus(status -> true, (request, response) -> {
                }).toEntity(String.class);
        assertEquals(200, created.getStatusCode().value(), created.getBody());
        userId = json(created).get("userId").asText();
        createdUserIds.add(userId);
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String id : createdUserIds) {
                    jdbc.update("DELETE FROM password_reset_tokens WHERE user_id = UNHEX(REPLACE(UPPER(?), '-', ''))", id);
                    jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(UPPER(?), '-', ''))", id);
                    jdbc.update("DELETE FROM platform_audit_events WHERE actor_user_id = ?", id);
                    jdbc.update("DELETE FROM audit_events WHERE actor_user_id = UNHEX(REPLACE(UPPER(?), '-', ''))", id);
                    jdbc.update("DELETE FROM workshops WHERE HEX(id) = REPLACE(UPPER(?), '-', '')", workshopIdOf(id));
                }
                jdbc.update("DELETE FROM workshop_memberships WHERE user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                jdbc.update("DELETE FROM users WHERE email_normalized = ?", email);
                for (String workshopId : createdWorkshopIds) {
                    jdbc.update("DELETE FROM workshops WHERE HEX(id) = REPLACE(UPPER(?), '-', '')", workshopId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }

    private String workshopIdOf(String uid) {
        try {
            return jdbc.queryForObject("SELECT HEX(workshop_id) FROM workshop_memberships WHERE user_id = UNHEX(REPLACE(UPPER(?), '-', '')) LIMIT 1",
                    String.class, uid);
        } catch (RuntimeException e) {
            return "00000000000000000000000000000000";
        }
    }

    private List<MimeMessage> capturedMails(int times) {
        ArgumentCaptor<MimeMessage> captor = ArgumentCaptor.forClass(MimeMessage.class);
        Mockito.verify(mailSender, Mockito.times(times)).send(captor.capture());
        return captor.getAllValues();
    }

    private String mailText(MimeMessage mime) throws Exception {
        StringBuilder out = new StringBuilder();
        collect(mime.getContent(), out);
        return out.toString();
    }

    private void collect(Object content, StringBuilder out) throws Exception {
        if (content instanceof MimeMultipart multipart) {
            for (int i = 0; i < multipart.getCount(); i++) {
                collect(multipart.getBodyPart(i).getContent(), out);
            }
        } else if (content instanceof java.io.InputStream stream) {
            out.append(new String(stream.readAllBytes(), java.nio.charset.StandardCharsets.UTF_8));
        } else {
            out.append(content);
        }
    }

    private String tokenFromMail(MimeMessage mime) throws Exception {
        String text = mailText(mime);
        int marker = text.indexOf("/reset-password?token=");
        assertTrue(marker >= 0, "mail must carry the reset link: " + text);
        String rest = text.substring(marker + "/reset-password?token=".length());
        return rest.split("[^A-Za-z0-9_-]")[0];
    }

    private String requestToken() throws Exception {
        ResponseEntity<String> resp = call("POST", "/api/v1/auth/password/request", null,
                Map.of("email", email));
        assertEquals(202, resp.getStatusCode().value(), resp.getBody());
        assertEquals("{}", resp.getBody().trim());
        return tokenFromMail(capturedMails(1).get(0));
    }

    @Test
    void requestSendsMailResetRevokesSessionsAndTokenIsSingleUse() throws Exception {
        JsonNode before = loginJson(email, OLD_PASSWORD);
        String oldAccess = before.get("accessToken").asText();
        String oldRefresh = before.get("refreshToken").asText();

        String token = requestToken();
        assertEquals(43, token.length(), "32 random bytes, base64url without padding");

        List<MimeMessage> mails = capturedMails(1);
        assertEquals(email, mails.get(0).getRecipients(Message.RecipientType.TO)[0].toString());
        assertTrue(mailText(mails.get(0)).contains("http://localhost:8090/reset-password?token="));

        // Stored value is the SHA-256 hash, never the raw token.
        Integer rawRows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM password_reset_tokens WHERE user_id = UNHEX(REPLACE(UPPER(?), '-', '')) AND token_hash = UNHEX(SHA2(?, 256))",
                Integer.class, userId, token);
        assertEquals(1, rawRows, "token_hash must be SHA-256(token)");

        ResponseEntity<String> reset = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", token, "newPassword", NEW_PASSWORD));
        assertEquals(200, reset.getStatusCode().value(), reset.getBody());
        assertEquals("{}", reset.getBody().trim());

        // New password works; old password and every old session are dead.
        assertNotNull(loginJson(email, NEW_PASSWORD).get("accessToken").asText());
        assertEquals(401, call("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", OLD_PASSWORD)).getStatusCode().value());
        assertEquals(401, call("GET", "/api/v1/auth/me", oldAccess, null).getStatusCode().value());
        assertEquals(401, call("POST", "/api/v1/auth/refresh", null,
                Map.of("refreshToken", oldRefresh)).getStatusCode().value());

        // Single use.
        ResponseEntity<String> reuse = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", token, "newPassword", "Another#12345"));
        assertEquals(400, reuse.getStatusCode().value(), reuse.getBody());
        assertTrue(reuse.getBody().contains("PASSWORD_RESET_TOKEN_USED"), reuse.getBody());

        // Audit trail exists for this user and carries no token/email values.
        Integer requested = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE actor_user_id = ? AND action_code = 'PASSWORD_RESET_REQUESTED'",
                Integer.class, userId);
        Integer completed = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE actor_user_id = ? AND action_code = 'PASSWORD_RESET_COMPLETED'",
                Integer.class, userId);
        Integer failed = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE actor_user_id = ? AND action_code = 'PASSWORD_RESET_FAILED'",
                Integer.class, userId);
        assertTrue(requested >= 1 && completed >= 1 && failed >= 1,
                "requested=" + requested + " completed=" + completed + " failed=" + failed);
        Integer leaking = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE actor_user_id = ? AND (COALESCE(after_json, '') LIKE ? OR COALESCE(reason, '') LIKE ?)",
                Integer.class, userId, "%" + token + "%", "%" + email + "%");
        assertEquals(0, leaking);
    }

    @Test
    void unknownEmailIsNeutralSendsNoMailAndBogusTokenFails() {
        ResponseEntity<String> resp = call("POST", "/api/v1/auth/password/request", null,
                Map.of("email", "nobody-" + UUID.randomUUID() + "@truereport.test"));
        assertEquals(202, resp.getStatusCode().value(), resp.getBody());
        assertEquals("{}", resp.getBody().trim());
        Mockito.verify(mailSender, Mockito.never()).send(Mockito.any(MimeMessage.class));

        ResponseEntity<String> bogus = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", "bogus-token-that-does-not-exist-0000", "newPassword", NEW_PASSWORD));
        assertEquals(400, bogus.getStatusCode().value(), bogus.getBody());
        assertTrue(bogus.getBody().contains("PASSWORD_RESET_TOKEN_INVALID"), bogus.getBody());
    }

    @Test
    void expiredTokenIsInvalidAndPasswordUnchanged() throws Exception {
        String token = requestToken();
        // Backdate through Hibernate's UTC binding (raw SQL UTC_TIMESTAMP()
        // would land in the future after the jdbc.time_zone conversion).
        Integer updated = transactionTemplate.execute(status ->
                entityManager.createQuery("update PasswordResetToken t set t.expiresAt = :past "
                                + "where t.userId = :userId")
                        .setParameter("past", java.time.LocalDateTime.now(java.time.ZoneOffset.UTC)
                                .minusMinutes(1))
                        .setParameter("userId", UUID.fromString(userId))
                        .executeUpdate());
        assertEquals(1, updated, "expiry backdate must hit exactly the live token");

        ResponseEntity<String> expired = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", token, "newPassword", NEW_PASSWORD));
        assertEquals(400, expired.getStatusCode().value(), expired.getBody());
        assertTrue(expired.getBody().contains("PASSWORD_RESET_TOKEN_INVALID"), expired.getBody());
        assertNotNull(loginJson(email, OLD_PASSWORD).get("accessToken").asText());
    }

    @Test
    void newRequestInvalidatesPreviousLiveToken() throws Exception {
        String first = requestToken();
        ResponseEntity<String> second = call("POST", "/api/v1/auth/password/request", null,
                Map.of("email", email));
        assertEquals(202, second.getStatusCode().value(), second.getBody());
        String secondToken = tokenFromMail(capturedMails(2).get(1));

        ResponseEntity<String> stale = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", first, "newPassword", NEW_PASSWORD));
        assertEquals(400, stale.getStatusCode().value(), stale.getBody());

        ResponseEntity<String> fresh = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", secondToken, "newPassword", NEW_PASSWORD));
        assertEquals(200, fresh.getStatusCode().value(), fresh.getBody());
    }

    @Test
    void policyFailureLeavesPasswordUnchangedAndTokenUsable() throws Exception {
        String token = requestToken();

        ResponseEntity<String> weak = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", token, "newPassword", "alllowercase1!"));
        assertEquals(422, weak.getStatusCode().value(), weak.getBody());
        assertTrue(weak.getBody().contains("PASSWORD_POLICY_VIOLATION"), weak.getBody());
        assertNotNull(loginJson(email, OLD_PASSWORD).get("accessToken").asText());

        ResponseEntity<String> strong = call("POST", "/api/v1/auth/password/reset", null,
                Map.of("token", token, "newPassword", NEW_PASSWORD));
        assertEquals(200, strong.getStatusCode().value(), strong.getBody());
    }
}
