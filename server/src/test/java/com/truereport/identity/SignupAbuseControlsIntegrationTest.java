package com.truereport.identity;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import jakarta.mail.Session;
import jakarta.mail.internet.MimeMessage;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.web.client.RestClient;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Properties;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M7-02 (spec §L abuse): the captcha gate and the disposable-domain blocklist
 * over the real signup endpoint, with the captcha provider faked by a
 * loopback HTTP server (never the real network). Pins: enabled captcha
 * rejects a blank or provider-rejected token before any mail/row, a valid
 * token passes and the canonical form carries the secret/response/remoteip,
 * a disposable domain gets the neutral 202 with no mail and no row, and a
 * normal domain still works.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "management.health.mail.enabled=false",
        "truereport.signup.enabled=true",
        // Every method shares one IP and one in-memory limiter: the budgets
        // are pinned in SignupRateLimitIntegrationTest instead.
        "truereport.signup.rate-limit.ip-max=100000",
        "truereport.signup.rate-limit.email-max=100000",
        "truereport.signup.captcha.enabled=true",
        "truereport.signup.captcha.provider=turnstile",
        "truereport.signup.captcha.secret=test-captcha-secret",
})
class SignupAbuseControlsIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String GOOD_TOKEN = "good-token";

    private static HttpServer captchaServer;
    private static final List<String> captchaBodies = new CopyOnWriteArrayList<>();

    @MockitoBean
    private JavaMailSender mailSender;

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> usedEmails = new ArrayList<>();

    @DynamicPropertySource
    static void captchaProperties(DynamicPropertyRegistry registry) throws IOException {
        captchaServer = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        captchaServer.createContext("/siteverify", exchange -> {
            String body = new String(exchange.getRequestBody().readAllBytes(),
                    StandardCharsets.UTF_8);
            captchaBodies.add(body);
            boolean success = body.contains("response=" + GOOD_TOKEN);
            byte[] out = ("{\"success\":" + success + "}").getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, out.length);
            exchange.getResponseBody().write(out);
            exchange.close();
        });
        captchaServer.start();
        registry.add("truereport.signup.captcha.verify-url",
                () -> "http://127.0.0.1:" + captchaServer.getAddress().getPort() + "/siteverify");
    }

    @AfterAll
    static void stopCaptchaServer() {
        if (captchaServer != null) {
            captchaServer.stop(0);
        }
    }

    @BeforeEach
    void mailSetup() {
        captchaBodies.clear();
        Mockito.when(mailSender.createMimeMessage())
                .thenAnswer(inv -> new MimeMessage(Session.getInstance(new Properties())));
    }

    @AfterEach
    void cleanup() {
        for (String email : usedEmails) {
            jdbc.update("DELETE FROM signup_email_verifications WHERE email_normalized = ?",
                    email.toLowerCase());
        }
        usedEmails.clear();
    }

    private String uniqueEmail(String label) {
        String email = "m702." + label + "." + RUN + "@truereport.test";
        usedEmails.add(email);
        return email;
    }

    private ResponseEntity<String> requestVerification(String email, String captchaToken) {
        Map<String, String> body = captchaToken == null
                ? Map.of("email", email)
                : Map.of("email", email, "captchaToken", captchaToken);
        return RestClient.builder().baseUrl("http://localhost:" + port).build()
                .post().uri("/api/v1/public/signup/request-verification")
                .contentType(MediaType.APPLICATION_JSON)
                .body(body)
                .retrieve().onStatus(status -> true, (req, res) -> {
                }).toEntity(String.class);
    }

    private int rows(String email) {
        Integer value = jdbc.queryForObject(
                "SELECT COUNT(*) FROM signup_email_verifications WHERE email_normalized = ?",
                Integer.class, email.toLowerCase());
        return value == null ? 0 : value;
    }

    @Test
    void rejectedCaptchaTokenIsRefusedBeforeMailOrRow() {
        String email = uniqueEmail("bad-captcha");

        ResponseEntity<String> response = requestVerification(email, "bad-token");

        assertEquals(400, response.getStatusCode().value(), response.getBody());
        assertTrue(response.getBody().contains("SIGNUP_CAPTCHA_INVALID"), response.getBody());
        Mockito.verify(mailSender, Mockito.never()).send(Mockito.any(MimeMessage.class));
        assertEquals(0, rows(email));
        assertEquals(1, captchaBodies.size(), "the token was actually redeemed");
    }

    @Test
    void missingCaptchaTokenIsRefusedWhenEnabled() {
        String email = uniqueEmail("no-captcha");

        ResponseEntity<String> response = requestVerification(email, null);

        assertEquals(400, response.getStatusCode().value(), response.getBody());
        Mockito.verify(mailSender, Mockito.never()).send(Mockito.any(MimeMessage.class));
        assertEquals(0, rows(email));
    }

    @Test
    void validCaptchaSendsTheCanonicalFormAndMail() {
        String email = uniqueEmail("captcha-ok");

        ResponseEntity<String> response = requestVerification(email, GOOD_TOKEN);

        assertEquals(202, response.getStatusCode().value(), response.getBody());
        assertEquals("{}", response.getBody().trim());
        Mockito.verify(mailSender, Mockito.times(1)).send(Mockito.any(MimeMessage.class));
        assertEquals(1, rows(email));
        String form = captchaBodies.get(0);
        assertTrue(form.contains("secret=test-captcha-secret"), form);
        assertTrue(form.contains("response=" + GOOD_TOKEN), form);
        assertTrue(form.contains("remoteip="), "the caller IP is forwarded to the provider");
    }

    @Test
    void disposableDomainStaysNeutralEvenWithAValidCaptcha() {
        String email = "someone@mailinator.com";

        ResponseEntity<String> response = requestVerification(email, GOOD_TOKEN);

        assertEquals(202, response.getStatusCode().value(), response.getBody());
        assertEquals("{}", response.getBody().trim(), "no enumeration hint");
        Mockito.verify(mailSender, Mockito.never()).send(Mockito.any(MimeMessage.class));
        assertEquals(0, rows(email));
    }

    @Test
    void normalDomainWithAValidCaptchaPasses() throws Exception {
        String email = uniqueEmail("normal-domain");

        ResponseEntity<String> response = requestVerification(email, GOOD_TOKEN);

        assertEquals(202, response.getStatusCode().value(), response.getBody());
        assertEquals(1, rows(email));
        assertTrue(objectMapper.readTree(response.getBody()).isEmpty());
    }
}
