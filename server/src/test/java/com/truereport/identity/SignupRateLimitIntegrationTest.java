package com.truereport.identity;

import jakarta.mail.Session;
import jakarta.mail.internet.MimeMessage;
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
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.Map;
import java.util.Properties;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * M7-01/M7 §E: the two signup budgets with lowered limits - the per-IP
 * budget is the auth filter's signup bucket (429 past it) and the per-email
 * budget is neutral (202, no mail) so probing an address learns nothing.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "management.health.mail.enabled=false",
        "truereport.signup.enabled=true",
        "truereport.signup.rate-limit.ip-window=PT1H",
        "truereport.signup.rate-limit.ip-max=3",
        "truereport.signup.rate-limit.email-window=PT24H",
        "truereport.signup.rate-limit.email-max=1",
})
class SignupRateLimitIntegrationTest {

    private static final String RUN = java.util.UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @MockitoBean
    private JavaMailSender mailSender;

    @Autowired
    private JdbcTemplate jdbc;

    @LocalServerPort
    private int port;

    private final String emailA = "m701.limit.a." + RUN + "@truereport.test";
    private final String emailB = "m701.limit.b." + RUN + "@truereport.test";
    private final String emailC = "m701.limit.c." + RUN + "@truereport.test";

    @BeforeEach
    void mailSetup() {
        Mockito.when(mailSender.createMimeMessage())
                .thenAnswer(inv -> new MimeMessage(Session.getInstance(new Properties())));
    }

    @AfterEach
    void cleanup() {
        for (String email : List.of(emailA, emailB, emailC)) {
            jdbc.update("DELETE FROM signup_email_verifications WHERE email_normalized = ?", email);
        }
    }

    private ResponseEntity<String> request(String email) {
        // SimpleClientHttpRequestFactory has no 429/Retry-After auto-retry:
        // the default HttpClient5 factory would sleep an hour on the intended
        // breach before returning the 429 this test asserts on.
        var factory = new org.springframework.http.client.SimpleClientHttpRequestFactory();
        factory.setReadTimeout(15_000);
        return RestClient.builder().baseUrl("http://localhost:" + port)
                .requestFactory(factory).build()
                .post().uri("/api/v1/public/signup/request-verification")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", email))
                .retrieve().onStatus(status -> true, (req, res) -> {
                }).toEntity(String.class);
    }

    @Test
    void perEmailBudgetIsNeutralAndPerIpBudgetIs429() {
        // 1st A: mail sent. 2nd A: email budget spent -> still 202, no mail.
        assertEquals(202, request(emailA).getStatusCode().value());
        assertEquals(202, request(emailA).getStatusCode().value());
        // 3rd request overall (B): mail sent, IP budget now spent.
        assertEquals(202, request(emailB).getStatusCode().value());
        // 4th from the same IP: throttled by the auth filter's signup bucket.
        ResponseEntity<String> blocked = request(emailC);
        assertEquals(429, blocked.getStatusCode().value(), blocked.getBody());

        Mockito.verify(mailSender, Mockito.times(2)).send(Mockito.any(MimeMessage.class));
        Integer aRows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM signup_email_verifications WHERE email_normalized = ?",
                Integer.class, emailA);
        Integer cRows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM signup_email_verifications WHERE email_normalized = ?",
                Integer.class, emailC);
        assertEquals(1, aRows, "one live row per email, the retry created none");
        assertEquals(0, cRows, "the throttled request stored nothing");
    }
}
