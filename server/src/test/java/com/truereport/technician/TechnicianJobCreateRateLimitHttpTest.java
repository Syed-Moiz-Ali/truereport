package com.truereport.technician;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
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

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * JC-02 rate limit over HTTP: with the per-user limit overridden to 1 the
 * second create in the rolling hour is rejected 429 JOB_CREATE_RATE_LIMITED.
 * The limiter state is per Spring context, so this class has exactly one test
 * method and its own context (unique override value).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.jobs.create-rate-per-user-per-hour=1",
})
class TechnicianJobCreateRateLimitHttpTest {

    private static final String TECH = "tech.a@truereport.test";
    private static final String ADMIN = "admin.a@truereport.test";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private RestClient client;
    private final List<String> jobIds = new ArrayList<>();

    private RestClient client() {
        if (client == null) {
            client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        }
        return client;
    }

    @AfterEach
    void cleanUp() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    for (String table : List.of(
                            "platform_job_assignments", "platform_job_status_history")) {
                        jdbc.update("DELETE FROM " + table + " WHERE job_id = ?", jobId);
                    }
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }

    private JsonNode read(String body) {
        try {
            return body == null || body.isBlank() ? null : objectMapper.readTree(body);
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        var spec = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return spec.retrieve().toEntity(String.class);
    }

    private String login(String email) {
        return read(raw("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .getBody()).get("accessToken").asText();
    }

    private Map<String, Object> body(String templateVersionId) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("templateVersionId", templateVersionId);
        body.put("customerName", "JC-02 Rate Customer");
        body.put("customerPhone", "+971500000021");
        body.put("vehicleVin", ("JT2" + UUID.randomUUID().toString().replace("-", ""))
                .toUpperCase(Locale.ROOT).substring(0, 17));
        body.put("vehicleMake", "Toyota");
        body.put("vehicleModel", "Yaris");
        body.put("vehicleYear", 2021);
        body.put("vehiclePlate", "JC02RATE");
        body.put("odometerValue", 1000);
        body.put("odometerUnit", "KM");
        body.put("transmission", "MANUAL");
        body.put("fuelType", "PETROL");
        body.put("preferredLanguage", "en");
        body.put("consentGranted", true);
        return body;
    }

    @Test
    void secondCreateWithinTheHourIsRateLimited() {
        String techToken = login(TECH);
        JsonNode templates = read(raw("GET", "/api/v1/workshop/template-versions/available",
                login(ADMIN), null).getBody());
        assertTrue(templates != null && templates.size() > 0, "no available template seeded");
        String templateVersionId = templates.get(0).get("versionId").asText();

        Boolean original = jdbc.queryForObject(
                "SELECT self_service_enabled FROM platform_template_versions WHERE id = ?",
                Boolean.class, templateVersionId);
        jdbc.update(
                "UPDATE platform_template_versions SET self_service_enabled = TRUE WHERE id = ?",
                templateVersionId);
        try {
            ResponseEntity<String> first = raw("POST", "/api/v1/technician/jobs", techToken,
                    body(templateVersionId));
            assertEquals(201, first.getStatusCode().value(), first.getBody());
            jobIds.add(read(first.getBody()).get("id").asText());

            try {
                ResponseEntity<String> second = raw("POST", "/api/v1/technician/jobs", techToken,
                        body(templateVersionId));
                fail("expected 429 but got " + second.getStatusCode().value() + " "
                        + second.getBody());
            } catch (HttpClientErrorException exception) {
                assertEquals(429, exception.getStatusCode().value(),
                        exception.getResponseBodyAsString());
                assertTrue(exception.getResponseBodyAsString().contains(
                        "JOB_CREATE_RATE_LIMITED"), exception.getResponseBodyAsString());
            }
        } finally {
            jdbc.update(
                    "UPDATE platform_template_versions SET self_service_enabled = ? WHERE id = ?",
                    original, templateVersionId);
        }
    }
}
