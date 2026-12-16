package com.truereport.shared.web;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * M1-08 over the real filter/MVC chain with a 64-byte cap override: binary
 * evidence uploads above the cap get the standard 413 problem before any
 * lookup, and a body at the cap passes through to the service (which answers
 * 404 for the unknown job - proving the cap let it through).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "EVIDENCE_MAX_BYTES=64",
})
class EvidenceUploadLimitHttpTest {

    private static final int CAP = 64;

    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private RestClient client;
    private String techToken;

    private RestClient client() {
        if (client == null) {
            client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        }
        return client;
    }

    private String technicianToken() {
        if (techToken == null) {
            ResponseEntity<String> response = client().post()
                    .uri("/api/v1/auth/login")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("email", "tech.a@truereport.test",
                            "password", TestCredentials.devSeedPassword()))
                    .retrieve().toEntity(String.class);
            try {
                techToken = objectMapper.readTree(response.getBody()).get("accessToken").asText();
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        }
        return techToken;
    }

    private HttpStatusCodeException put(String path, byte[] body) {
        try {
            ResponseEntity<String> response = client().put()
                    .uri(path)
                    .header(HttpHeaders.AUTHORIZATION, "Bearer " + technicianToken())
                    .contentType(MediaType.APPLICATION_OCTET_STREAM)
                    .body(body)
                    .retrieve().toEntity(String.class);
            fail("expected an error but got " + response.getStatusCode().value()
                    + ": " + response.getBody());
            return null;
        } catch (HttpStatusCodeException e) {
            return e;
        }
    }

    private JsonNode expectProblem(HttpStatusCodeException error, HttpStatus status, String code) {
        // Numeric compare: Spring 7 renamed PAYLOAD_TOO_LARGE to CONTENT_TOO_LARGE.
        assertEquals(status.value(), error.getStatusCode().value(),
                error.getResponseBodyAsString());
        String raw = error.getResponseBodyAsString();
        assertFalse(raw.contains("stackTrace"), "must not leak a stack trace: " + raw);
        try {
            JsonNode body = objectMapper.readTree(raw);
            assertEquals(status.value(), body.get("status").asInt(), raw);
            assertEquals(code, body.get("code").asText(), raw);
            assertTrue(body.hasNonNull("messageKey"), raw);
            assertTrue(body.has("traceId"), raw);
            return body;
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String evidencePath() {
        return "/api/v1/technician/jobs/" + UUID.randomUUID() + "/items/ENG-OIL-01/evidence/"
                + UUID.randomUUID() + "/content";
    }

    private String vehiclePhotoPath() {
        return "/api/v1/technician/jobs/" + UUID.randomUUID() + "/vehicle-photo/"
                + UUID.randomUUID() + "/content";
    }

    @Test
    void overCapEvidenceUploadIs413Problem() {
        JsonNode body = expectProblem(put(evidencePath(), new byte[CAP + 1]),
                HttpStatus.PAYLOAD_TOO_LARGE, "EVIDENCE_TOO_LARGE");
        assertEquals("error.evidence.tooLarge", body.get("messageKey").asText());
    }

    @Test
    void overCapVehiclePhotoUploadIs413Problem() {
        JsonNode body = expectProblem(put(vehiclePhotoPath(), new byte[CAP + 1]),
                HttpStatus.PAYLOAD_TOO_LARGE, "EVIDENCE_TOO_LARGE");
        assertEquals("error.evidence.tooLarge", body.get("messageKey").asText());
    }

    @Test
    void bodyAtTheCapReachesTheService() {
        // The cap passes; the service then rejects the unknown job.
        expectProblem(put(evidencePath(), new byte[CAP]),
                HttpStatus.NOT_FOUND, "JOB_NOT_FOUND");
    }
}
