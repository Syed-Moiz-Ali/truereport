package com.truereport.jobs;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import io.micrometer.core.instrument.MeterRegistry;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * M2-05: with {@code truereport.legacy.jobs-retirement} ON, every legacy jobs
 * endpoint answers 410 {@code LEGACY_ENDPOINT_RETIRED} in the standard
 * problem-detail shape and keeps counting with {@code outcome=retired}.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.legacy.jobs-retirement=true",
})
class LegacyJobsRetirementTest {

    private static final String BASE = "/api/v1/workshop/legacy/jobs";

    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private MeterRegistry meterRegistry;

    @LocalServerPort
    private int port;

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

    private ResponseEntity<String> raw(String path, String token) {
        return client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().toEntity(String.class);
    }

    private String tokenOf(String email) {
        String body = client().post().uri("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .retrieve().toEntity(String.class).getBody();
        return read(body).get("accessToken").asText();
    }

    private void expectRetired(String token, String path) {
        try {
            raw(path, token);
            fail("expected 410 LEGACY_ENDPOINT_RETIRED from " + path);
        } catch (HttpClientErrorException e) {
            assertEquals(410, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains("LEGACY_ENDPOINT_RETIRED"),
                    e.getResponseBodyAsString());
        }
    }

    private double legacyCounter(String path, String outcome) {
        var counter = meterRegistry.find("legacy.endpoint")
                .tags("path", path, "outcome", outcome).counter();
        return counter == null ? 0 : counter.count();
    }

    @Test
    void everyLegacyRouteReturns410WithStableCode() {
        String wsA = tokenOf("admin.a@truereport.test");
        expectRetired(wsA, BASE + "/counts");
        expectRetired(wsA, BASE);
        expectRetired(wsA, BASE + "/" + UUID.randomUUID() + "/assignments");
    }

    @Test
    void retiredCallsStillCountWithRetiredOutcome() {
        String wsA = tokenOf("admin.a@truereport.test");
        String countsPath = "/workshop/legacy/jobs/counts";
        String listPath = "/workshop/legacy/jobs";
        String assignmentsPath = "/workshop/legacy/jobs/{id}/assignments";
        double countsBefore = legacyCounter(countsPath, "retired");
        double listBefore = legacyCounter(listPath, "retired");
        double assignmentsBefore = legacyCounter(assignmentsPath, "retired");

        expectRetired(wsA, BASE + "/counts");
        expectRetired(wsA, BASE);
        expectRetired(wsA, BASE + "/" + UUID.randomUUID() + "/assignments");

        assertEquals(countsBefore + 1, legacyCounter(countsPath, "retired"), 0.0);
        assertEquals(listBefore + 1, legacyCounter(listPath, "retired"), 0.0);
        assertEquals(assignmentsBefore + 1, legacyCounter(assignmentsPath, "retired"), 0.0);
    }
}
