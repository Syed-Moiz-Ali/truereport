package com.truereport.identity;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.micrometer.core.instrument.MeterRegistry;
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
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Properties;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M7-01 (spec §L): public signup E2E over HTTP - neutral request (known and
 * unknown emails look identical, mail only for a new email), hashed 24h
 * token, verify exchanges it for a single-use completion credential,
 * complete provisions exactly one org + first branch + ORG_OWNER + Starter
 * TRIALING subscription in one transaction and auto-logs-in, duplicate
 * emails stay neutral, expired/weak-password/reused tokens are rejected
 * without partial rows. Mail is captured from the mocked JavaMailSender; no
 * token/email/password is ever logged.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        // The mocked JavaMailSender would break MailHealthContributor at boot.
        "management.health.mail.enabled=false",
        // Signup is dark by default (§M); this suite exercises the enabled flow.
        "truereport.signup.enabled=true",
        // Every method shares one IP and one in-memory limiter: the budgets
        // are pinned in SignupRateLimitIntegrationTest instead.
        "truereport.signup.rate-limit.ip-max=100000",
        "truereport.signup.rate-limit.email-max=100000",
})
class SignupIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PASSWORD = "Signup#Strong123";

    @MockitoBean
    private JavaMailSender mailSender;

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private TransactionTemplate transactionTemplate;
    @Autowired
    private jakarta.persistence.EntityManager entityManager;
    @Autowired
    private MeterRegistry meterRegistry;

    @LocalServerPort
    private int port;

    private final List<String> createdOrgIds = new ArrayList<>();
    private final List<String> createdWorkshopIds = new ArrayList<>();
    private final List<String> createdUserIds = new ArrayList<>();
    private final List<String> usedEmails = new ArrayList<>();

    @BeforeEach
    void mailSetup() {
        Mockito.when(mailSender.createMimeMessage())
                .thenAnswer(inv -> new MimeMessage(Session.getInstance(new Properties())));
    }

    @AfterEach
    void cleanup() {
        try {
            for (String orgId : createdOrgIds) {
                jdbc.update("DELETE FROM subscription_events WHERE subscription_id IN "
                        + "(SELECT id FROM subscriptions WHERE organisation_id = UNHEX(REPLACE(?, '-', '')))",
                        orgId);
                jdbc.update("DELETE FROM subscriptions WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))",
                        orgId);
                jdbc.update("DELETE FROM organisation_memberships "
                        + "WHERE organisation_id = UNHEX(REPLACE(?, '-', ''))", orgId);
            }
            for (String workshopId : createdWorkshopIds) {
                jdbc.update("DELETE FROM workshop_memberships "
                        + "WHERE workshop_id = UNHEX(REPLACE(?, '-', ''))", workshopId);
                jdbc.update("DELETE FROM workshops WHERE id = UNHEX(REPLACE(?, '-', ''))", workshopId);
            }
            for (String userId : createdUserIds) {
                jdbc.update("DELETE FROM refresh_tokens WHERE user_id = UNHEX(REPLACE(?, '-', ''))",
                        userId);
            }
            for (String orgId : createdOrgIds) {
                jdbc.update("DELETE FROM organisations WHERE id = UNHEX(REPLACE(?, '-', ''))", orgId);
            }
            for (String userId : createdUserIds) {
                jdbc.update("DELETE FROM users WHERE id = UNHEX(REPLACE(?, '-', ''))", userId);
            }
            for (String email : usedEmails) {
                jdbc.update("DELETE FROM signup_email_verifications WHERE email_normalized = ?",
                        email.toLowerCase());
            }
        } catch (RuntimeException ignored) {
        } finally {
            createdOrgIds.clear();
            createdWorkshopIds.clear();
            createdUserIds.clear();
            usedEmails.clear();
        }
    }

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private ResponseEntity<String> call(String path, Object body) {
        return client().post().uri(path).contentType(MediaType.APPLICATION_JSON)
                .body(body)
                .retrieve().onStatus(status -> true, (request, response) -> {
                }).toEntity(String.class);
    }

    private JsonNode json(ResponseEntity<String> resp) {
        try {
            return objectMapper.readTree(resp.getBody());
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String uniqueEmail(String label) {
        String email = "m701." + label + "." + RUN + "@truereport.test";
        usedEmails.add(email);
        return email;
    }

    private ResponseEntity<String> requestVerification(String email) {
        return call("/api/v1/public/signup/request-verification", Map.of("email", email));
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
        int marker = text.indexOf("/signup/verify?token=");
        assertTrue(marker >= 0, "mail must carry the signup link: " + text);
        String rest = text.substring(marker + "/signup/verify?token=".length());
        return rest.split("[^A-Za-z0-9_-]")[0];
    }

    /** request -> verify and returns the completion credential. */
    private String verifiedCredential(String email) throws Exception {
        assertEquals(202, requestVerification(email).getStatusCode().value());
        ArgumentCaptor<MimeMessage> captor = ArgumentCaptor.forClass(MimeMessage.class);
        Mockito.verify(mailSender, Mockito.atLeastOnce()).send(captor.capture());
        List<MimeMessage> mails = captor.getAllValues();
        String rawToken = tokenFromMail(mails.get(mails.size() - 1));
        ResponseEntity<String> verified = call("/api/v1/public/signup/verify",
                Map.of("token", rawToken));
        assertEquals(200, verified.getStatusCode().value(), verified.getBody());
        String credential = json(verified).get("completionToken").asText();
        assertNotNull(credential);
        assertFalse(credential.isBlank());
        return credential;
    }

    private Map<String, Object> completeBody(String credential, String orgName, String branchName,
                                             String password) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("completionToken", credential);
        body.put("orgName", orgName);
        body.put("branchName", branchName);
        body.put("ownerName", "M7 Owner " + RUN);
        body.put("password", password);
        return body;
    }

    private int count(String sql, Object... args) {
        Integer value = jdbc.queryForObject(sql, Integer.class, args);
        return value == null ? 0 : value;
    }

    @Test
    void requestVerifyCompleteProvisionsTrialOrgAndAutoLogsIn() throws Exception {
        String email = uniqueEmail("happy");
        String orgName = "M701 Happy " + RUN;
        String branchName = "M701 Happy Branch " + RUN;

        ResponseEntity<String> requested = requestVerification(email);
        assertEquals(202, requested.getStatusCode().value(), requested.getBody());
        assertEquals("{}", requested.getBody().trim(), "neutral empty body");

        MimeMessage mail = capturedMails(1).get(0);
        assertEquals(email, mail.getRecipients(Message.RecipientType.TO)[0].toString());
        String rawToken = tokenFromMail(mail);
        assertEquals(43, rawToken.length(), "32 random bytes, base64url without padding");
        assertEquals(1, count("SELECT COUNT(*) FROM signup_email_verifications "
                + "WHERE email_normalized = ? AND token_hash = UNHEX(SHA2(?, 256))", email, rawToken),
                "only the SHA-256 hash is stored");

        ResponseEntity<String> verified = call("/api/v1/public/signup/verify",
                Map.of("token", rawToken));
        assertEquals(200, verified.getStatusCode().value(), verified.getBody());
        String credential = json(verified).get("completionToken").asText();

        // §G.1: verification alone creates no tenant row.
        assertEquals(0, count("SELECT COUNT(*) FROM organisations WHERE name = ?", orgName));
        assertEquals(0, count("SELECT COUNT(*) FROM users WHERE email_normalized = ?", email));

        double completedBefore = meterRegistry
                .counter("truereport.signup.complete", "result", "completed").count();
        ResponseEntity<String> completed = call("/api/v1/public/signup/complete",
                completeBody(credential, orgName, branchName, PASSWORD));
        assertEquals(201, completed.getStatusCode().value(), completed.getBody());
        // M7-08 activation: the org-provisioning completion is the funnel's
        // conversion step and is counted exactly once.
        assertEquals(completedBefore + 1, meterRegistry
                        .counter("truereport.signup.complete", "result", "completed").count(),
                "signup completion counter");
        JsonNode session = json(completed);
        String accessToken = session.get("accessToken").asText();
        assertNotNull(session.get("refreshToken").asText());
        String orgId = session.get("activeOrganisationId").asText();
        String branchId = session.get("activeWorkshopId").asText();
        String userId = session.get("user").get("id").asText();
        createdOrgIds.add(orgId);
        createdWorkshopIds.add(branchId);
        createdUserIds.add(userId);

        // Exactly one org + first branch, ACTIVE and linked.
        assertEquals(1, count("SELECT COUNT(*) FROM organisations WHERE "
                + "id = UNHEX(REPLACE(?, '-', '')) AND name = ? AND status = 'ACTIVE'", orgId, orgName));
        assertEquals(1, count("SELECT COUNT(*) FROM workshops WHERE "
                + "id = UNHEX(REPLACE(?, '-', '')) AND organisation_id = UNHEX(REPLACE(?, '-', '')) "
                + "AND name = ?", branchId, orgId, branchName));
        assertTrue(session.get("organisations").get(0).get("slug").asText()
                .startsWith("m701-happy-"));

        // Owner: new ACTIVE user, hashed password, ORG_OWNER + WORKSHOP_ADMIN primaries.
        assertEquals(1, count("SELECT COUNT(*) FROM users WHERE id = UNHEX(REPLACE(?, '-', '')) "
                + "AND email_normalized = ? AND status = 'ACTIVE' "
                + "AND password_hash <> ?", userId, email, PASSWORD));
        assertEquals(1, count("SELECT COUNT(*) FROM organisation_memberships WHERE "
                + "organisation_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', '')) "
                + "AND org_role = 'ORG_OWNER' AND is_primary = TRUE AND status = 'ACTIVE'",
                orgId, userId));
        assertEquals(1, count("SELECT COUNT(*) FROM workshop_memberships WHERE "
                + "workshop_id = UNHEX(REPLACE(?, '-', '')) AND user_id = UNHEX(REPLACE(?, '-', '')) "
                + "AND member_role = 'WORKSHOP_ADMIN' AND is_primary = TRUE AND status = 'ACTIVE'",
                branchId, userId));

        // M3-01 hook: Starter trial started in the same transaction.
        assertEquals(1, count("SELECT COUNT(*) FROM subscriptions WHERE "
                + "organisation_id = UNHEX(REPLACE(?, '-', '')) AND status = 'TRIALING' "
                + "AND plan_id = (SELECT id FROM plans WHERE code = 'STARTER') "
                + "AND trial_ends_at IS NOT NULL AND trial_ends_at = current_period_end", orgId));

        // Token consumed and audit trail present without email/token values.
        assertEquals(1, count("SELECT COUNT(*) FROM signup_email_verifications "
                + "WHERE email_normalized = ? AND consumed_at IS NOT NULL", email));
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events "
                + "WHERE action_code = 'SIGNUP_COMPLETED' AND organisation_id = ?", orgId));
        assertEquals(1, count("SELECT COUNT(*) FROM platform_audit_events "
                + "WHERE action_code = 'ORG_CREATED' AND organisation_id = ?", orgId));
        assertEquals(0, count("SELECT COUNT(*) FROM platform_audit_events "
                + "WHERE (COALESCE(after_json, '') LIKE ? OR COALESCE(reason, '') LIKE ?)",
                "%" + email + "%", "%" + credential + "%"));

        // Auto-login session is real.
        ResponseEntity<String> me = client().get().uri("/api/v1/auth/me")
                .header("Authorization", "Bearer " + accessToken)
                .retrieve().onStatus(status -> true, (request, response) -> {
                }).toEntity(String.class);
        assertEquals(200, me.getStatusCode().value(), me.getBody());
        assertEquals(email, json(me).get("user").get("email").asText());

        // The owner can log in with the chosen password.
        ResponseEntity<String> login = call("/api/v1/auth/login",
                Map.of("email", email, "password", PASSWORD));
        assertEquals(200, login.getStatusCode().value(), login.getBody());

        // Single use: the completion credential is dead after provisioning.
        ResponseEntity<String> replay = call("/api/v1/public/signup/complete",
                completeBody(credential, orgName, branchName, PASSWORD));
        assertEquals(400, replay.getStatusCode().value(), replay.getBody());
        assertEquals(1, count("SELECT COUNT(*) FROM organisations WHERE name = ?", orgName));
    }

    @Test
    void duplicateEmailAfterCompletionStaysNeutralAndSendsNoMail() throws Exception {
        String email = uniqueEmail("dup");
        String orgName = "M701 Dup " + RUN;
        String credential = verifiedCredential(email);
        ResponseEntity<String> completed = call("/api/v1/public/signup/complete",
                completeBody(credential, orgName, "M701 Dup Branch " + RUN, PASSWORD));
        assertEquals(201, completed.getStatusCode().value(), completed.getBody());
        JsonNode session = json(completed);
        createdOrgIds.add(session.get("activeOrganisationId").asText());
        createdWorkshopIds.add(session.get("activeWorkshopId").asText());
        createdUserIds.add(session.get("user").get("id").asText());

        // §G.2: a repeat signup for the same email is neutral - same 202, no mail,
        // no second trial/org.
        ResponseEntity<String> again = requestVerification(email);
        assertEquals(202, again.getStatusCode().value(), again.getBody());
        assertEquals("{}", again.getBody().trim());
        Mockito.verify(mailSender, Mockito.times(1)).send(Mockito.any(MimeMessage.class));
        assertEquals(1, count("SELECT COUNT(*) FROM organisations WHERE name = ?", orgName));
        assertEquals(0, count("SELECT COUNT(*) FROM signup_email_verifications "
                + "WHERE email_normalized = ? AND consumed_at IS NULL", email));
    }

    @Test
    void existingAccountEmailIsNeutralAndSendsNoMail() {
        String email = "platform@truereport.test";
        ResponseEntity<String> requested = requestVerification(email);
        assertEquals(202, requested.getStatusCode().value(), requested.getBody());
        assertEquals("{}", requested.getBody().trim());
        Mockito.verify(mailSender, Mockito.never()).send(Mockito.any(MimeMessage.class));
        assertEquals(0, count("SELECT COUNT(*) FROM signup_email_verifications "
                + "WHERE email_normalized = ?", email));
    }

    @Test
    void verifyTokenIsSingleUseAndBogusTokensAre400() throws Exception {
        String email = uniqueEmail("single");
        assertEquals(202, requestVerification(email).getStatusCode().value());
        String rawToken = tokenFromMail(capturedMails(1).get(0));

        assertEquals(200, call("/api/v1/public/signup/verify",
                Map.of("token", rawToken)).getStatusCode().value());
        // The emailed link is rotated to the completion credential: reuse fails.
        ResponseEntity<String> reuse = call("/api/v1/public/signup/verify",
                Map.of("token", rawToken));
        assertEquals(400, reuse.getStatusCode().value(), reuse.getBody());
        assertTrue(reuse.getBody().contains("SIGNUP_TOKEN_INVALID"), reuse.getBody());

        ResponseEntity<String> bogus = call("/api/v1/public/signup/verify",
                Map.of("token", "bogus-token-that-does-not-exist-0000"));
        assertEquals(400, bogus.getStatusCode().value(), bogus.getBody());
        assertTrue(bogus.getBody().contains("SIGNUP_TOKEN_INVALID"), bogus.getBody());

        ResponseEntity<String> bogusComplete = call("/api/v1/public/signup/complete",
                completeBody("bogus-token-that-does-not-exist-0000",
                        "M701 Bogus " + RUN, "M701 Bogus Branch " + RUN, PASSWORD));
        assertEquals(400, bogusComplete.getStatusCode().value(), bogusComplete.getBody());
        assertEquals(0, count("SELECT COUNT(*) FROM organisations WHERE name = ?",
                "M701 Bogus " + RUN));
    }

    @Test
    void expiredCompletionCredentialIsRejectedAndCreatesNothing() throws Exception {
        String email = uniqueEmail("expired");
        String orgName = "M701 Expired " + RUN;
        String credential = verifiedCredential(email);
        Integer updated = transactionTemplate.execute(status ->
                entityManager.createQuery("update SignupVerification v set v.expiresAt = :past "
                                + "where v.emailNormalized = :email")
                        .setParameter("past", java.time.LocalDateTime.now(java.time.ZoneOffset.UTC)
                                .minusMinutes(1))
                        .setParameter("email", email)
                        .executeUpdate());
        assertEquals(1, updated);

        ResponseEntity<String> completed = call("/api/v1/public/signup/complete",
                completeBody(credential, orgName, "M701 Expired Branch " + RUN, PASSWORD));
        assertEquals(400, completed.getStatusCode().value(), completed.getBody());
        assertTrue(completed.getBody().contains("SIGNUP_TOKEN_INVALID"), completed.getBody());
        assertEquals(0, count("SELECT COUNT(*) FROM organisations WHERE name = ?", orgName));
    }

    @Test
    void passwordPolicyFailureKeepsCredentialUsable() throws Exception {
        String email = uniqueEmail("policy");
        String orgName = "M701 Policy " + RUN;
        String credential = verifiedCredential(email);

        ResponseEntity<String> weak = call("/api/v1/public/signup/complete",
                completeBody(credential, orgName, "M701 Policy Branch " + RUN, "alllowercase1!"));
        assertEquals(422, weak.getStatusCode().value(), weak.getBody());
        assertTrue(weak.getBody().contains("PASSWORD_POLICY_VIOLATION"), weak.getBody());
        assertEquals(0, count("SELECT COUNT(*) FROM organisations WHERE name = ?", orgName));

        ResponseEntity<String> strong = call("/api/v1/public/signup/complete",
                completeBody(credential, orgName, "M701 Policy Branch " + RUN, PASSWORD));
        assertEquals(201, strong.getStatusCode().value(), strong.getBody());
        JsonNode session = json(strong);
        createdOrgIds.add(session.get("activeOrganisationId").asText());
        createdWorkshopIds.add(session.get("activeWorkshopId").asText());
        createdUserIds.add(session.get("user").get("id").asText());
    }

    @Test
    void slugCollisionGetsNumericSuffix() throws Exception {
        String name = "M701 Slug " + RUN;
        for (int i = 0; i < 2; i++) {
            String email = uniqueEmail("slug" + i);
            String credential = verifiedCredential(email);
            ResponseEntity<String> completed = call("/api/v1/public/signup/complete",
                    completeBody(credential, name, "M701 Slug Branch " + i + " " + RUN, PASSWORD));
            assertEquals(201, completed.getStatusCode().value(), completed.getBody());
            JsonNode session = json(completed);
            createdOrgIds.add(session.get("activeOrganisationId").asText());
            createdWorkshopIds.add(session.get("activeWorkshopId").asText());
            createdUserIds.add(session.get("user").get("id").asText());
            String slug = session.get("organisations").get(0).get("slug").asText();
            assertEquals(i == 0 ? "m701-slug-" + RUN : "m701-slug-" + RUN + "-2", slug);
        }
    }

    @Test
    void invalidEmailIsRejectedBeforeAnyWork() {
        ResponseEntity<String> resp = requestVerification("not-an-email");
        assertEquals(422, resp.getStatusCode().value(), resp.getBody());
        Mockito.verify(mailSender, Mockito.never()).send(Mockito.any(MimeMessage.class));
        assertEquals(0, count("SELECT COUNT(*) FROM signup_email_verifications "
                + "WHERE email_normalized = ?", "not-an-email"));
    }
}
